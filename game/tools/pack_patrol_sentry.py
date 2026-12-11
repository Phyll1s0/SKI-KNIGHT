"""Bake steps, guard, cut and release around a single boot baseline."""
import argparse
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from pack_vault_lynx import motion


def ink(tile):
    alpha = np.array(tile.getchannel("A"))
    contours = cv2.findContours((alpha>160).astype("uint8"),cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_SIMPLE)[0]
    mask = np.zeros_like(alpha)
    cv2.drawContours(mask,[max(contours,key=cv2.contourArea)],-1,255,cv2.FILLED)
    tile.putalpha(Image.fromarray(np.minimum(alpha,cv2.dilate(mask,np.ones((3,3),np.uint8)))))
    return tile.crop(tile.getbbox())


def bake(master, legacy, out):
    original = Image.open(legacy).convert("RGBA")
    poses = [np.array(original.crop((i*256,0,(i+1)*256,original.height))) for i in range(4)]
    sheet = Image.open(master).convert("RGBA")
    w,h = sheet.width//3,sheet.height//2
    keys = [ink(sheet.crop((i%3*w,i//3*h,(i%3+1)*w,(i//3+1)*h))) for i in range(6)]
    ref = Image.fromarray(poses[0]).getbbox()
    scale = (ref[3]-ref[1])/keys[0].height
    for k in keys:
        k = k.resize((round(k.width*scale),round(k.height*scale)),Image.Resampling.LANCZOS)
        ys,xs = np.where(np.array(k.getchannel("A"))>128)
        root = round(np.median(xs[ys > k.height*0.84]))
        tile = Image.new("RGBA",(256,original.height))
        tile.alpha_composite(k,(128-root,140-k.height))
        poses.append(np.array(tile))
    flow = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    atlas = poses[:4]+list(motion(poses[0],poses[1],flow))
    for a,b in [(1,4),(4,5),(5,6),(6,7),(7,3),(3,8),(8,9),(9,0),(0,4),(9,1)]:
        atlas.extend(motion(poses[a],poses[b],flow))
        atlas.append(poses[b])
    assert len(atlas)==36
    result = Image.new("RGBA",(6*256,6*original.height))
    for i,frame in enumerate(atlas):
        result.paste(Image.fromarray(frame),(i%6*256,i//6*original.height))
    result.save(out,lossless=True,method=6)


if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for field in ("master","legacy","output"): p.add_argument(field,type=Path)
    args=p.parse_args()
    bake(args.master,args.legacy,args.output)
