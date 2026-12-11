# /// script
# dependencies = ["mido==1.3.3", "numpy>=2", "soundfile>=0.13", "pyloudnorm==0.1.1"]
# ///
"""Render the five trail scores (only Glacier Maze and Snowy Peak require the SoundFont).

uv run game/tools/render_score.py /path/to/GeneralUser-GS.sf2
"""
import argparse
from pathlib import Path

from render_feature_music import OUT, RIDGE, Score, render
from trail_atmospheres import BEDS, render_bed


def phrase(s, channel, at, notes, velocity, transpose=0):
    for i, (offset, pitch, duration) in enumerate(notes):
        s.note(channel, at+offset, pitch+transpose, duration, velocity-(0,5,2,7)[i%4])


def sounding_ice():
    s = Score(79,24*4)
    s.patch(0,46,84,40,42)  # harp
    s.patch(1,11,77,70,46)  # vibraphone
    s.patch(2,73,76,37,43)  # flute answers from across the gorge
    s.patch(3,42,80,65,29)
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
        for off,k,d in [(0,r,2.12),(1.53,m,1.45),(3.02,h,.88)]:
            if (off>3 and bar%2) or (bar%4==3 and off>1): continue
            s.note(0,b+off,k,d,59 if off==0 else 48)
        if not bar%2:
            notes = calls[(bar//2)%4]
            # Keep the shape of the call, an octave down. Let the answer finish
            # the phrase instead of doubling every note with a bright echo.
            phrase(s,1,b,notes[:-1],63,-12)
            off,k,d = notes[-1]
            s.note(2,b+off+.12,k if k<=67 else k-12,d+.22,55)
        if 4<=bar<22: s.note(3,b+.24,r,3.06,51)
    return s


def last_ascent():
    s = Score(78,32*3)
    s.patch(0,60,79,60,47)  # solitary horn, further back than the cello
    s.patch(1,0,84,39,40)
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
        s.note(1,b,r+12,1.88,58)
        for off,k in [(.81,lo),(1.85,hi)]:
            if bar%4==3 and off>1: continue
            s.note(1,b+off,k,1.12,49)
        if 16<=bar<24:
            # The cello recalls the title melody, now up on the pass.
            phrase(s,2,b,RIDGE[bar%8],67,-12)
        elif bar%8 in (0,4,6):
            phrase(s,0,b,ridge[(bar//2)%4],64)
        if 8<=bar<16 or bar>=24:
            s.note(2,b+.07,r,2.35,65)
        if bar>=24 and bar%4!=3: s.note(3,b+.19,hi,2.52,46)
    return s


TRAILS = {
    "glacier_maze": (sounding_ice,-27.5,1450), "snowy_peak": (last_ascent,-26,2200),
}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("soundfont", type=Path)
    parser.add_argument("--only", nargs="+", choices=[*TRAILS,*BEDS])
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    for name in args.only or [*TRAILS,*BEDS]:
        if name in BEDS:
            render_bed(name, OUT/(name+".ogg"))
            continue
        compose,target,cutoff = TRAILS[name]
        render(compose(), OUT/(name+".ogg"), args.soundfont, target, lowpass_hz=cutoff)
