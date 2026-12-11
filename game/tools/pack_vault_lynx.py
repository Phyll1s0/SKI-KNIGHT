"""Register the 4x4 lynx master and bake short, opaque motion inbetweens."""
import argparse
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

SIZE = (288, 160)
SOLE = 149
# Anchor the ribs rather than the bounding box: tail and reaching paws swing freely.
RIBS = [256, 259, 257, 262, 247, 249, 244, 251, 245, 247, 242, 251, 237, 237, 252, 250]
CLIPS = [[0, 1, 2, 3, 0], [4, 5, 6, 7, 4], [4, 8, 9, 10, 11, 15, 4], [4, 12, 13, 14, 15, 4]]


def register(im, index):
    row, col = divmod(index, 4)
    cell = np.array(im.crop((round(col*im.width/4), round(row*im.height/4),
                             round((col+1)*im.width/4), round((row+1)*im.height/4))))
    rgb = cell[:, :, :3].astype(np.int16)
    ink = ((cell[:, :, 3] > 215) | (rgb.min(axis=2) < 126) | (rgb[:, :, 2]-rgb[:, :, 0] > 43)).astype('uint8')
    contours, _ = cv2.findContours(ink, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    mask = np.zeros_like(ink)
    cv2.drawContours(mask, [max(contours, key=cv2.contourArea)], -1, 255, cv2.FILLED)
    cell[:, :, 3] = mask
    sole = np.where(mask)[0].max()
    cell = Image.fromarray(cell).resize((round(cell.shape[1]*0.68), round(cell.shape[0]*0.68)), Image.Resampling.LANCZOS)
    tile = Image.new("RGBA", SIZE)
    left, _, right, _ = cell.getbbox()
    x = min(SIZE[0]-right-1, max(1-left, 144-round(RIBS[index]*0.68)))
    tile.alpha_composite(cell, (x, SOLE-round(sole*0.68)))
    return np.array(tile)


def motion(a, b, flow):
    # Advect one silhouette at a time, never crossfade two sets of paws.
    h, w = a.shape[:2]
    x, y = np.meshgrid(np.arange(w, dtype='float32'), np.arange(h, dtype='float32'))
    for src, dst in [(a,b), (b,a)]:
        gray = lambda img: cv2.cvtColor(img[:, :, :3], cv2.COLOR_RGB2GRAY) * (img[:, :, 3] > 100)
        f = flow.calc(gray(src), gray(dst), None)
        yield cv2.remap(src, x-f[:, :, 0]/3, y-f[:, :, 1]/3, cv2.INTER_LINEAR)


def build(master, old, out):
    poses = [register(Image.open(master).convert('RGBA'), i) for i in range(16)]
    frames = [poses[4]]
    flow = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    for idx, seq in enumerate(CLIPS):
        for a, b in zip(seq, seq[1:]):
            frames.append(poses[a])
            frames.extend(motion(poses[a], poses[b], flow))
        if idx: frames.append(poses[seq[-1]])
    old = Image.open(old).convert('RGBA')
    for i in (10,11):
        tile = Image.new('RGBA', SIZE)
        pose = old.crop((320*i,0,320*(i+1),220)).resize((262,180),Image.Resampling.LANCZOS)
        tile.alpha_composite(pose, (13,SOLE-178))
        frames.append(np.array(tile))
    assert len(frames) == 63
    sheet = Image.new('RGBA',(SIZE[0]*9,SIZE[1]*7))
    for i, frame in enumerate(frames):
        sheet.paste(Image.fromarray(frame),(i%9*SIZE[0],i//9*SIZE[1]))
    sheet.save(out, lossless=True, method=6)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('master', type=Path)
    p.add_argument('legacy', type=Path)
    p.add_argument('output', type=Path)
    args = p.parse_args()
    build(args.master, args.legacy, args.output)
