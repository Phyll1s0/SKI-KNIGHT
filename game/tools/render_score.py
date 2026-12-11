# /// script
# dependencies = ["mido==1.3.3", "numpy>=2", "soundfile>=0.13", "pyloudnorm==0.1.1"]
# ///
"""Render just the five trail scores with the same SoundFont and tools as the title cue.

uv run game/tools/render_score.py /path/to/GeneralUser-GS.sf2
"""
import argparse
from pathlib import Path

from render_feature_music import OUT, RIDGE, Score, render


def phrase(s, channel, at, notes, velocity, transpose=0):
    for i, (offset, pitch, duration) in enumerate(notes):
        s.note(channel, at+offset, pitch+transpose, duration, velocity-(0,5,2,7)[i%4])


def first_tracks():
    s = Score(84,32*3)
    s.patch(0,25,91,41,26)  # steel-string fingerpicking
    s.patch(1,71,94,68,32)  # clarinet
    s.patch(2,45,77,60,15)
    s.patch(3,0,89,78,29)
    changes = [(43,55,62,69),(42,54,62,66),(40,55,59,64),(48,55,60,64),
               (47,55,62,67),(45,57,60,64),(50,57,62,66),(43,55,62,67)]
    road = [
        [(.5,62,.7),(1.5,67,1.3),(3,71,.8),(4,69,.45),(4.5,66,1.12)],
        [(0,67,1.8),(2.25,64,.57),(3.5,62,.92),(5,60,.73)],
        [(.5,59,.48),(1,62,.8),(2,67,1.48),(4,69,.6),(5,72,.75)],
        [(0,69,1.2),(1.5,66,1.12),(3,67,2.15)],
    ]
    for bar in range(32):
        b = bar*3
        root,low,mid,top = changes[bar%8]
        sparse = 16<=bar<24
        for off,n,d,v in [(0,root,1.35,73),(.52,mid,.7,58),(1.04,top,.66,64),
                          (1.5,low,.94,66),(2.04,mid,.64,56),(2.53,top,.42,59)]:
            if (sparse or bar%4==3) and off>1.5: continue
            s.note(0,b+off,n,d,v)
        if not bar%2:
            phrase(s,3 if sparse else 1,b,road[(bar//2)%4],68 if sparse else 78)
        if 8<=bar<16 or bar>=24: s.note(2,b+.013,root,.63,68)
        if bar>=24 and bar%2: s.note(3,b+1.5,top+5,1.15,54)
    return s


def sounding_ice():
    s = Score(79,24*4)
    s.patch(0,46,96,40,38)  # harp
    s.patch(1,11,86,74,42)  # vibraphone
    s.patch(2,73,89,34,38)  # flute answers from across the gorge
    s.patch(3,42,76,67,26)
    beds = [(50,57,64),(48,55,62),(43,55,59),(50,57,62),
            (47,54,62),(45,55,64),(48,55,62),(45,57,64)]
    calls = [
        [(.5,69,.9),(2,72,1.25),(4.75,71,.58),(6,67,1.15)],
        [(0,62,1.32),(2.75,67,.64),(4,69,1.8)],
        [(.75,66,.68),(2,69,.78),(3.5,74,1.35),(6.5,71,.79)],
        [(0,67,1.65),(3,64,1.20),(5.5,62,1.42)],
    ]
    for bar in range(24):
        b = bar*4
        r,m,h = beds[bar%8]
        for off,k,d in [(0,r,1.6),(.79,m,.85),(1.49,h,1.21),(3.01,m,.82)]:
            if bar%4==3 and off>1: continue
            s.note(0,b+off,k,d,68 if off==0 else 57)
        if not bar%2:
            notes = calls[(bar//2)%4]
            phrase(s,2 if 8<=bar<16 else 1,b,notes,70)
            off,k,_ = notes[-1]
            s.note(1 if 8<=bar<16 else 2,b+off+.64,k-12,.57,49)
        if 8<=bar<20: s.note(3,b+.2,r,2.62,57)
    return s


def lee_of_the_ridge():
    s = Score(91,24*5)
    s.patch(0,41,99,62,24)  # viola
    s.patch(1,70,84,43,31)  # bassoon
    s.patch(2,24,91,77,20)
    roots = (45,43,50,45,41,48,43,40)
    gusts = [
        [(0,64,2.65),(3,62,1.37),(5.5,59,2.68)],
        [(.5,57,1.40),(2.5,62,1.72),(5,65,2.25),(8,64,.82)],
        [(0,60,2.1),(3,65,1.66),(5.5,67,2.18),(8,64,1.18)],
        [(0,62,2.72),(4,59,1.20),(6.5,57,1.96)],
    ]
    for bar in range(24):
        b = bar*5
        r = roots[bar%8]
        for off,k in [(0,r),(1.52,r+7),(3,r+12),(3.78,r+7)]:
            if bar%4==3 and off>=3: continue
            s.note(2,b+off,k,1.05,67 if off==0 else 56)
        if not bar%2:
            middle = 8<=bar<16
            phrase(s,1 if middle else 0,b,gusts[(bar//2)%4],75,-7 if middle else 0)
        if bar%2 and bar%4!=3:
            s.note(0 if 8<=bar<16 else 1,b+2.02,r+7,2.18,61)
    return s


def under_the_lamp():
    s = Score(69,24*4)
    s.patch(0,71,91,59,39)  # low clarinet
    s.patch(1,12,84,78,40)  # soft wooden resonator, separate from the metal machinery
    s.patch(2,42,88,34,37)
    rooms = [
        [(.5,53,1.28),(2.5,54,.86),(5,48,1.85)],
        [(0,51,1.54),(3.25,55,.63),(5.5,53,1.32)],
        [(1,56,1.35),(3,60,.87),(4.75,58,1.27),(7,55,.68)],
        [(.5,54,2.04),(4,53,2.70)],
    ]
    for bar in range(24):
        b = bar*4
        r = (41,41,39,44,37,46,42,41)[bar%8]
        if not bar%2:
            phrase(s,2 if 8<=bar<16 else 0,b,rooms[(bar//2)%4],73)
        if bar%4!=3:
            s.note(2 if not 8<=bar<16 else 0,b+.06,r,2.53,61)
        for off,key,v in [(.75,r+19,60),(2.63,r+12,53),(3.37,r+19,42)]:
            if (bar%2 and off<2) or (bar%4==3 and off>3): continue
            s.note(1,b+off,key,.61,v)
    return s


def last_ascent():
    s = Score(78,32*3)
    s.patch(0,60,89,60,40)  # solitary horn
    s.patch(1,0,95,39,36)
    s.patch(2,42,90,72,30)
    s.patch(3,48,75,81,40)
    beds = [(38,57,66),(37,57,64),(35,54,62),(43,55,62),
            (42,57,62),(40,55,64),(45,57,64),(38,54,62)]
    ridge = [
        [(.5,62,1.77),(2.5,66,1.16),(4,69,1.55)],
        [(0,71,2.32),(3.25,67,.89),(4.5,62,1.15)],
        [(.75,66,1.27),(2.5,69,1.57),(4.5,67,1.12)],
        [(0,64,1.63),(2,61,.84),(3.5,62,1.83)],
    ]
    for bar in range(32):
        b = bar*3
        r,lo,hi = beds[bar%8]
        s.note(1,b,r+12,1.32,65)
        for off,k in [(.56,lo),(1.54,hi),(2.48,lo)]:
            if bar%4==3 and off>1.9: continue
            s.note(1,b+off,k,.91,57)
        if 16<=bar<24:
            # The cello recalls the title melody, now up on the pass.
            phrase(s,2,b,RIDGE[bar%8],75,-12)
        elif not bar%2:
            phrase(s,0,b,ridge[(bar//2)%4],74)
        if 8<=bar<16 or bar>=24:
            s.note(2,b+.07,r,2.35,65)
        if bar>=24 and bar%4!=3: s.note(3,b+.19,hi+7,2.52,51)
    return s


TRAILS = {
    "snow_entrance": (first_tracks,-19.5), "glacier_maze": (sounding_ice,-20.5),
    "blizzard": (lee_of_the_ridge,-20), "ice_cave": (under_the_lamp,-21),
    "snowy_peak": (last_ascent,-19.5),
}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("soundfont", type=Path)
    parser.add_argument("--only", nargs="+", choices=TRAILS)
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    for name in args.only or TRAILS:
        compose,target = TRAILS[name]
        render(compose(), OUT/(name+".ogg"), args.soundfont, target)
