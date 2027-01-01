# /// script
# dependencies = ["fonttools==4.63.0"]
# ///
"""Build the in-game heading subset: uv run tools/build_heading_font.py MaShanZheng-Regular.ttf

Based on Ma Shan Zheng 2.003 (SIL OFL, see assets/fonts/LICENSE.MaShanZheng.txt).
The input is the full, unmodified font, not the in-game subset.
"""

import argparse
import hashlib
import re
from pathlib import Path

from fontTools import subset
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

GAME = Path(__file__).resolve().parents[1]
OUTPUT = GAME / "assets/fonts/MaShanZheng-Chapters.ttf"
SOURCE_SHA256 = "6d2546bb189c732a8ca29af9e22457b152387d158aa459e4ac2ce1e51788b7fb"


def draw_part(font, pen, char, contours, left, right, rise):
    """Keep the original pen weight vertically, fit the radical horizontally."""
    glyf = font["glyf"]
    shape = RecordingPen()
    glyf[font.getBestCmap()[ord(char)]].draw(shape, glyf)
    paths = []
    for op, points in shape.value:
        if op == "moveTo":
            paths.append([])
        paths[-1].append((op, points))
    strokes = [stroke for i in contours for stroke in paths[i]]
    xs = [pt[0] for _, points in strokes for pt in points if pt is not None]
    scale = (right - left) / (max(xs) - min(xs))
    target = TransformPen(pen, (scale, 0, 0, 1, left - min(xs) * scale, rise))
    for op, points in strokes:
        getattr(target, op)(*points)


def insert(font, char, width, pen):
    name = f"uni{ord(char):04X}"
    outline = pen.glyph()
    outline.recalcBounds(font["glyf"])
    font["glyf"][name] = outline
    font["hmtx"][name] = (width, outline.xMin)
    for table in font["cmap"].tables:
        if table.isUnicode() and table.format in (4, 12):
            table.cmap[ord(char)] = name


def extend(font):
    # 瞭望台: combine 目 from 睇 and 尞 from 嘹 on the same 1000-unit grid.
    pen = TTGlyphPen(None)
    draw_part(font, pen, "睇", [0, 1, 2, 3], 36, 300, 12)
    draw_part(font, pen, "嘹", [0, 1, 2, 5, 6, 7], 320, 988, -5)
    insert(font, "瞭", 1000, pen)
    pen = TTGlyphPen(None)
    draw_part(font, pen, "•", [0], 170, 330, 40)
    insert(font, "·", 500, pen)
    # A tapered right arrow for before/after values, absent from the source.
    pen = TTGlyphPen(None)
    pen.moveTo((78, 385))
    pen.qCurveTo((270, 422), (718, 412))
    pen.lineTo((580, 560))
    pen.qCurveTo((566, 586), (606, 589))
    pen.qCurveTo((753, 481), (904, 378))
    pen.qCurveTo((788, 331), (609, 172))
    pen.qCurveTo((569, 162), (584, 204))
    pen.lineTo((716, 346))
    pen.qCurveTo((369, 345), (144, 310))
    pen.qCurveTo((91, 327), (78, 385))
    pen.closePath()
    insert(font, "→", 1000, pen)
    # Identify the derivative independently, retaining the original credit and OFL.
    names = {
        1: "Ski Knight Brush",
        3: "1.000;SkiKnightBrush-Regular",
        4: "Ski Knight Brush Regular",
        5: "Version 1.000",
        6: "SkiKnightBrush-Regular",
    }
    for key, value in names.items():
        font["name"].setName(value, key, 3, 1, 0x409)
    font["head"].fontRevision = 1.0


def repertoire():
    # Include room names and journal text: a title can be assembled at runtime.
    points = set(range(32, 127))
    # Keep previous editions legible when old letters are restored from a save.
    points.update(map(ord, "行囊自定义项“”　事剖呀因垫如强忘恨愿扁挣捡振棒楣楚漫牲牺猎睡税筝纤肉脱许话谓负贡责赶踩辰造食属泊涸蹄颜误吸撑随"))
    points.update(map(ord, "乱什供凶变吐吧呼增容将巅帮彻利危境夺奏建循态懂据攀曾状理罩视证识辨扰抄捆拗掩搓摔敬春昼术杂果槛欢此汽泛海淌疫硌称筷箭粮素肆蒸蔽虐虚警踪追适醒镶闪陡零费找绽"))
    points.update(map(ord, "威射旋笨胁除"))
    points.update(map(ord, "剧情日志忽效范豹输"))
    points.update(map(ord, "仿喷宣常捷掷摩施永电竞符篇维超较隧马"))
    for folder in ("scripts", "autoload", "scenes"):
        for path in (GAME / folder).rglob("*"):
            if path.suffix in {".gd", ".tscn", ".tres"}:
                for text in re.findall(r'"(?:\\.|[^"\\\n])*"', path.read_text(encoding="utf-8")):
                    points.update(map(ord, text))
    return points


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, nargs="?")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("-o", "--output", type=Path, default=OUTPUT)
    options = parser.parse_args()
    if options.check:
        with TTFont(options.output) as face:
            missing = sorted(chr(n) for n in repertoire() - face.getBestCmap().keys() if chr(n).isalpha() or chr(n) == "→")
        if missing:
            parser.error("Regenerate the brush face. Missing: " + "".join(missing))
        print("Heading glyphs covered")
        parser.exit()
    if not options.source:
        parser.error("Pass MaShanZheng-Regular.ttf to rebuild the heading face")
    # Contour indices are specific to the pinned release.
    if hashlib.sha256(options.source.read_bytes()).hexdigest() != SOURCE_SHA256:
        parser.error("Expected the original Ma Shan Zheng 2.003, SHA256 " + SOURCE_SHA256)
    if options.output.resolve() == options.source.resolve():
        parser.error("Choose a separate destination for the subset")
    face = TTFont(options.source, recalcTimestamp=False)
    extend(face)
    points = repertoire()
    # FontTools silently drops unknown codepoints. Navigation symbols use the
    # print face, but a new name must not ship with even one missing letter.
    missing = sorted(chr(n) for n in points - face.getBestCmap().keys() if chr(n).isalpha())
    if missing:
        parser.error("Missing heading glyphs: " + " ".join(missing))
    settings = subset.Options(name_IDs=["*"], name_languages=["*"], name_legacy=True, layout_features=["*"])
    job = subset.Subsetter(options=settings)
    job.populate(unicodes=points)
    job.subset(face)
    face.save(options.output)
    print(f"{len(face.getBestCmap())} characters: {options.output}")
