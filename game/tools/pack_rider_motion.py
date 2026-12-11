"""Bake registered half-poses for both rider outfits from the same choreography."""
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/generated/animation"
PAIRS = json.loads((ROOT / "scripts/player/rider_tweens.json").read_text())


def build(name):
    sheet = Image.open(ART / (name + ".png")).convert("RGBA")
    w, h = sheet.width // 12, sheet.height // 2
    out = Image.new("RGBA", (sheet.width, h * 4))
    out.paste(sheet)
    tiles = [np.array(sheet.crop((i%12*w, i//12*h, (i%12+1)*w, (i//12+1)*h))) for i in range(24)]
    gray = [cv2.cvtColor(t[:,:,:3], cv2.COLOR_RGB2GRAY) * (t[:,:,3] > 64) for t in tiles]
    flow = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    x, y = np.meshgrid(np.arange(w, dtype="float32"), np.arange(h, dtype="float32"))
    for i, (a, b) in enumerate(PAIRS, 24):
        # Advect one painted silhouette, rather than dissolving two swords and four boots.
        d = flow.calc(gray[a], gray[b], None)
        tile = cv2.remap(tiles[a], x - d[:,:,0]*0.5, y - d[:,:,1]*0.5, cv2.INTER_LINEAR)
        out.paste(Image.fromarray(tile), (i % 12*w, i // 12*h))
    out.save(ART / (name + "_motion.webp"), lossless=True, method=6)


if __name__ == "__main__":
    for skin in ("alpine_rider", "alpine_rider_blonde"):
        build(skin)
