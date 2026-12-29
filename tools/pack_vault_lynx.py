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


def register_six(master):
    """Keep the withers registered; the tail and striking paw may extend freely."""
    sheet = Image.open(master).convert("RGBA")
    poses = []
    for i in range(6):
        w, h = sheet.width // 3, sheet.height // 2
        tile = sheet.crop((i%3*w, i//3*h, (i%3+1)*w, (i//3+1)*h))
        alpha = np.array(tile.getchannel("A"))
        contour = cv2.findContours((alpha > 160).astype("uint8"), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)[0]
        mask = np.zeros_like(alpha)
        cv2.drawContours(mask, [max(contour, key=cv2.contourArea)], -1, 255, cv2.FILLED)
        tile.putalpha(Image.fromarray(np.minimum(alpha, cv2.dilate(mask,np.ones((3,3),np.uint8)))))
        tile = tile.resize((round(w*0.54), round(h*0.54)), Image.Resampling.LANCZOS)
        left, _, right, foot = tile.getbbox()
        canvas = Image.new("RGBA", SIZE)
        x = min(SIZE[0]-2-right,max(2-left,144-round(276*0.54)))
        canvas.alpha_composite(tile,(x,SOLE+1-foot))
        poses.append(np.array(canvas))
    return poses


def settle_frames(original, master, flow):
    poses = register_six(master)
    # The hips settle after the toes: lower this drawing around the planted sole.
    low = np.array(Image.fromarray(poses[5]).transform(SIZE,Image.Transform.AFFINE,
                   (1,0,0,0,1.08,-SOLE*0.08),Image.Resampling.BICUBIC))
    for clip in [[original[19],*poses[:3],original[0]], [original[35],poses[3],poses[4],low,poses[5],original[0]]]:
        for a,b in zip(clip,clip[1:]):
            yield from motion(a,b,flow)
            yield b


def rush_frames(idle, master, flow):
    clip = [idle, *register_six(master), idle]
    for a,b,count in zip(clip,clip[1:],(3,4,4,4,5,4,3)):
        # In the long brake the elbow gives before the rear feet catch up.
        h,w = a.shape[:2]
        x,y = np.meshgrid(np.arange(w,dtype='float32'),np.arange(h,dtype='float32'))
        gray = lambda tile: cv2.cvtColor(tile[:,:,:3],cv2.COLOR_RGB2GRAY)*(tile[:,:,3]>100)
        ab = flow.calc(gray(a),gray(b),None)
        ba = flow.calc(gray(b),gray(a),None)
        for n in range(1,count):
            t = n/count
            src,field,f = (a,ab,t) if t<=0.5 else (b,ba,1-t)
            yield cv2.remap(src,x-field[:,:,0]*f,y-field[:,:,1]*f,cv2.INTER_LINEAR)
        yield b


def build(master, old, out, settle, rush):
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
    frames.extend(list(settle_frames(frames, settle, flow)))
    assert len(frames) == 90
    frames.extend(rush_frames(frames[0],rush,flow))
    assert len(frames) == 117
    sheet = Image.new('RGBA',(SIZE[0]*9,SIZE[1]*13))
    for i, frame in enumerate(frames):
        sheet.paste(Image.fromarray(frame),(i%9*SIZE[0],i//9*SIZE[1]))
    sheet.save(out, lossless=True, method=6)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('master', type=Path)
    p.add_argument('legacy', type=Path)
    p.add_argument('output', type=Path)
    p.add_argument('settle', type=Path, help='3x2 claw and landing key drawings')
    p.add_argument('rush', type=Path, help='3x2 grounded charge key drawings')
    args = p.parse_args()
    build(args.master, args.legacy, args.output, args.settle, args.rush)
