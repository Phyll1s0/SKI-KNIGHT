# /// script
# dependencies = ["fonttools==4.63.0"]
# ///
"""Build the Roman alphabet and numeral subset with uv run tools/build_menu_font.py NotoSerifCJKsc-Regular.otf.

Use --check to validate the shipped subset offline. Source (OFL 1.1):
https://github.com/notofonts/noto-cjk/blob/f8d157532fbfaeda587e826d4cd5b21a49186f7c/Serif/OTF/SimplifiedChinese/NotoSerifCJKsc-Regular.otf
"""

import argparse
import hashlib
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

GAME = Path(__file__).resolve().parents[1]
OUTPUT = GAME / "assets/fonts/SkiKnight-Menu.otf"
SOURCE_SHA256 = "2a2eae2628df83556c54018c41e20fa532c1b862c5256ae8b3f23feb918d12ca"


def repertoire():
    # The Roman face takes priority in the font stack. Do not add Han
    # characters here, even when English and Chinese share a single label.
    points = set(range(0x20, 0x7F)) | set(range(0xA0, 0x100))
    points.update(range(0xFF01, 0xFF5F))
    points.update(map(ord, "·×÷−–—…‘’“”‰"))
    return points


def build(source, points):
    with TTFont(source, recalcTimestamp=False) as font:
        options = subset.Options(layout_features=["kern", "liga"], hinting=False,
                                 name_IDs=["*"], name_languages=["*"])
        job = subset.Subsetter(options=options)
        job.populate(unicodes=points)
        job.subset(font)
        # Give the derivative its own family, retaining authorship and OFL notices.
        family = "Ski Knight Menu"
        postscript = "SkiKnightMenu-Regular"
        names = {1: family, 3: "2.003;" + postscript, 4: family, 6: postscript}
        for record in font["name"].names:
            if record.nameID in names:
                record.string = names[record.nameID].encode(record.getEncoding())
        cff = font["CFF "].cff
        cff.fontNames[0] = postscript
        cff[0].FullName = cff[0].FamilyName = family
        for fd in cff[0].FDArray:
            fd.FontName = fd.FontName.replace("NotoSerifCJKsc-Regular", postscript)
        font.save(OUTPUT)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, nargs="?")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    points = repertoire()
    if not args.check:
        if not args.source or hashlib.sha256(args.source.read_bytes()).hexdigest() != SOURCE_SHA256:
            parser.error("Expected upstream Noto Serif CJK SC Regular 2.003")
        build(args.source, points)
    with TTFont(OUTPUT) as face:
        if points != face.getBestCmap().keys():
            parser.error("Regenerate the Roman alphabet and numeral subset from the pinned source")
    print(f"{len(points)} characters covered; {OUTPUT.stat().st_size:,} bytes")


if __name__ == "__main__":
    main()
