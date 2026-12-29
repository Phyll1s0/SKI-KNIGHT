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
    out = Image.new("RGBA", (sheet.width, h * (2 + len(PAIRS) // 12)))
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
    # The last two rows are painted, registered links, not generated half-poses.
    path = ART / (name + "_motion.webp")
    with Image.open(path) as registered:
        if registered.size != (sheet.width, h * 7):
            raise ValueError(f"Missing painted rider links in {path}")
        atlas = registered.convert("RGBA")
    atlas.paste(out)
    atlas.save(path, lossless=True, method=6)


def pack_actor(source, name, cols, keys):
    """Quarter steps in both directions. The runtime selects the nearest key
    at each end of a link; never alpha-dissolve two separate silhouettes."""
    sheet = np.asarray(Image.open(ART / source).convert("RGBA"))
    tiles = list(np.split(sheet, cols, axis=1))
    h, w = tiles[0].shape[:2]
    gray = [cv2.cvtColor(t, cv2.COLOR_RGBA2GRAY) * (t[:, :, 3] > 64) for t in tiles]
    grid = np.dstack(np.meshgrid(np.arange(w), np.arange(h))).astype("float32")
    flow = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    for a, b in keys:
        forward = flow.calc(gray[a], gray[b], None)
        back = flow.calc(gray[b], gray[a], None)
        for src, vector, t in [(a,forward,0.25), (a,forward,0.5), (b,back,0.25)]:
            pos = grid - vector*t
            for _ in range(2):
                pos = grid - cv2.remap(vector,pos,None,cv2.INTER_LINEAR)*t
            tiles.append(cv2.remap(tiles[src],pos,None,cv2.INTER_LINEAR))
    atlas = np.vstack([np.hstack(tiles[i:i+cols]) for i in range(0,len(tiles),cols)])
    Image.fromarray(atlas).save(ART / (name + "_motion.webp"), lossless=True, method=5)


if __name__ == "__main__":
    for skin in ("alpine_rider", "alpine_rider_blonde"):
        build(skin)
    tracks = json.loads((ROOT / "scripts/enemies/pose_links.json").read_text())
    pack_actor("snow_king_timeline_12x320.png","snow_king",12,tracks["king"])
    pack_actor("armored_ice_bear_timeline_12x320.png","armored_bear",12,tracks["bear"])
    pack_actor("ice_cat_poses.png","ice_cat",5,tracks["cat"])
