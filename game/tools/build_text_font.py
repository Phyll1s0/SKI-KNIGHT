# /// script
# dependencies = ["fonttools==4.63.0"]
# ///
"""Regenerate the print face with uv run game/tools/build_text_font.py [--check]."""

import argparse
import hashlib
import re
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

GAME = Path(__file__).resolve().parents[1]
FONTS = GAME / "assets/fonts"
SOURCE = FONTS / "NotoSansCJKsc-Regular.otf"
SOURCE_SHA256 = "2c76254f6fc379fddfce0a7e84fb5385bb135d3e399294f6eeb6680d0365b74b"
OUTPUT = FONTS / "NotoSansSC-Trail.otf"


def repertoire():
    # Include captions from older saves, keyboard labels and UI punctuation.
    with TTFont(FONTS / "MaShanZheng-Chapters.ttf") as headings:
        points = set(headings.getBestCmap())
    points.update(range(32, 256))
    points.update(range(0xFF01, 0xFF60))
    points.update(range(0x3000, 0x3040))
    # Also cover common Chinese from saved notes that predate the current
    # scripts. GB 2312's first level contains the 3,755 most frequent glyphs.
    for row in range(0xB0, 0xD8):
        line = b"".join(bytes((row, col)) for col in range(0xA1, 0xFF))
        points.update(map(ord, line.decode("gb2312", errors="ignore")))
    for folder in ("scenes", "scripts", "assets", "autoload", "tests"):
        for path in (GAME / folder).rglob("*"):
            if path.suffix not in {".gd", ".tscn", ".tres", ".json", ".csv"}:
                continue
            text = path.read_text(encoding="utf-8")
            points.update(map(ord, text))
            points.update(int(n, 16) for n in re.findall(r"\\u([0-9a-fA-F]{4})", text))
    return points


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="check coverage without modifying the font")
    args = parser.parse_args()
    if hashlib.sha256(SOURCE.read_bytes()).hexdigest() != SOURCE_SHA256:
        parser.error("Expected the original bundled Noto Sans CJK SC font")
    font = TTFont(SOURCE, recalcTimestamp=False)
    requested = repertoire()
    missing = sorted(chr(i) for i in requested - font.getBestCmap().keys() if chr(i).isalpha())
    if missing:
        parser.error("Missing in source: " + " ".join(missing))
    points = requested.intersection(font.getBestCmap())
    if not args.check:
        # The game lays out horizontal simplified Chinese, not alternate CJK locales.
        options = subset.Options(layout_features=["kern", "liga"], hinting=False,
                                 name_IDs=["*"], name_languages=["*"])
        job = subset.Subsetter(options=options)
        job.populate(unicodes=points)
        job.subset(font)
        font.save(OUTPUT)
    with TTFont(OUTPUT) as result:
        absent = points - result.getBestCmap().keys()
        if absent:
            parser.error("Regenerate the print face. Missing: " + "".join(map(chr, sorted(absent))))
    print(f"{len(points)} characters covered; {OUTPUT.stat().st_size:,} bytes")


if __name__ == "__main__":
    main()
