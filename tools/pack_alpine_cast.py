"""Register the three approved RGBA model sheets. Requires Pillow, not Godot."""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageChops

# Survey each boot independently in the master artwork, not the frame's bounding box.
BOOTS = [
    (115,307,181,306),(402,305,465,301),(706,298,779,304),(1013,288,1082,297),
    (54,609,207,610),(456,611,515,604),(725,571,772,570),(1020,611,1097,611),
    (91,943,186,948),(386,940,480,946),(685,941,781,947),(984,936,1085,946),
    (91,1274,183,1283),(376,1279,490,1287),(685,1281,790,1287),(988,1283,1095,1288),
    (96,432,295,437),(601,417,724,436),(983,433,1215,433),(1528,430,1613,436),
    (197,869,272,874),(622,868,697,875),(1074,870,1134,875),(1518,868,1613,874),
]
MAIN_X = [[0,281,577,872,1193],[0,283,574,879,1193],[0,272,568,877,1193],[0,280,612,892,1193]]
MAIN_Y = [0,318,630,964,1319]
GAIT_X = [0,442,887,1330,1774]
GAIT_Y = [0,448,887]

def cut(im, box, seed):
    cell = im.crop(box)
    alpha = cell.getchannel("A")
    mask = alpha.point(lambda a: 255 if a > 65 else 0)
    x, y = seed[0]-box[0], seed[1]-box[1]
    candidates = [(dx*dx+dy*dy, x+dx, y+dy) for dy in range(-12,4) for dx in range(-12,13)
                  if 0 <= x+dx < cell.width and 0 <= y+dy < cell.height and mask.getpixel((x+dx,y+dy))]
    _, x, y = min(candidates)
    ImageDraw.floodfill(mask,(x,y),128)
    mask = mask.point(lambda a: 255 if a==128 else 0).filter(ImageFilter.MaxFilter(5))
    cell.putalpha(ImageChops.darker(alpha,mask))
    return cell

def build_rider(master, gait, output):
    sheet = Image.new("RGBA",(256*len(BOOTS),208))
    bindings = []
    hair_boxes = []
    for i,(lx,ly,rx,ry) in enumerate(BOOTS):
        row,col = divmod(i if i<16 else i-16,4)
        xs,ys = (MAIN_X[row], MAIN_Y) if i<16 else (GAIT_X,GAIT_Y)
        box=(xs[col],ys[row],xs[col+1],ys[row+1])
        cell=cut(master if i<16 else gait,box,(rx,ry-6))
        scale = 0.555 if i<16 else 0.392
        # The downhill foot is drawn in front; stagger the bindings slightly in depth.
        dx = round(128-((lx+rx)*0.5-box[0])*scale)
        dy = round(184-(ry-box[1])*scale)
        cell=cell.resize((round(cell.width*scale),round(cell.height*scale)),Image.Resampling.LANCZOS)
        tile=Image.new("RGBA",(256,208))
        tile.alpha_composite(cell,(dx,dy))
        sheet.paste(tile,(256*i,0))
        bindings.append((round(dx+(lx-box[0])*scale),round(dy+(ly-box[1])*scale),
                         round(dx+(rx-box[0])*scale),184))
        # Sample only the blue hair above the scarf, never the coat or the silver blade.
        opaque = tile.getchannel("A").point(lambda a: 255 if a>125 else 0).getbbox()
        hair_top = opaque[1]
        if i in (10,11,12): hair_top = round(dy+((717 if i<12 else 1035)-box[1])*scale)
        hair_boxes.append((256*i+40,hair_top,256*i+216,min(182,hair_top+(44 if i<16 else 48))))
    def grid(strip):
        atlas=Image.new("RGBA",(12*256,416))
        for row in range(2):
            atlas.paste(strip.crop((row*3072,0,(row+1)*3072,208)),(0,row*208))
        return atlas
    grid(sheet).save(output/"alpine_rider.png")
    blonde=sheet.copy()
    for box in hair_boxes:
        piece=sheet.crop(box)
        pixels=piece.load()
        for y in range(piece.height):
            for x in range(piece.width):
                r,g,b,a=pixels[x,y]
                if a and b>r+10 and b>g+4 and 45 < r and abs(g-r) < 52:
                    pixels[x,y]=(min(255,round(b*1.035)),min(255,round(g*0.97+b*0.05)),min(255,round(r*0.90)),a)
        blonde.paste(piece,box[:2])
    grid(blonde).save(output/"alpine_rider_blonde.png")
    print("Rear / front boot contact, in tile pixels:",bindings)

def build_foes(master, output):
    rows=[("pass_sentry",[(153,890),(466,890),(766,890),(1060,890)],624,915,0.48),
          ("pass_mortar",[(150,1181),(465,1181),(776,1181),(1080,1181)],922,1254,0.52)]
    for name,feet,top,bottom,scale in rows:
        sheet=Image.new("RGBA",(1024,160))
        for i,(x,y) in enumerate(feet):
            left=[0,318,630,946][i]
            right=[318,630,946,1254][i]
            cell=cut(master,(left,top,right,bottom),(x,y-18))
            cell=cell.resize((round(cell.width*scale),round(cell.height*scale)),Image.Resampling.LANCZOS)
            bounds=cell.getchannel("A").point(lambda a: 255 if a>130 else 0).getbbox()
            tile=Image.new("RGBA",(256,160))
            tile.alpha_composite(cell,(round(128-(x-left)*scale),140-bounds[3]))
            sheet.paste(tile,(256*i,0))
        sheet.save(output/(name+".png"))

if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for key in ("cast","rider","gait","output"): p.add_argument(key,type=Path)
    args=p.parse_args()
    args.output.mkdir(exist_ok=True,parents=True)
    cast,rider,gait=(Image.open(f).convert("RGBA") for f in (args.cast,args.rider,args.gait))
    if (cast.size,rider.size,gait.size)!=((1254,1254),(1193,1319),(1774,887)):
        p.error("Expected the registered cast (1254x1254), rider (1193x1319) and gait (1774x887) masters")
    build_rider(rider,gait,args.output)
    build_foes(cast,args.output)
