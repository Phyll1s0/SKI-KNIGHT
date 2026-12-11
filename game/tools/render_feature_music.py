# /// script
# dependencies = ["mido==1.3.3", "numpy>=2", "soundfile>=0.13", "pyloudnorm==0.1.1"]
# ///
"""Render the two original concert cues: uv run render_feature_music.py /path/to/GeneralUser-GS.sf2

Use FluidSynth on PATH and S. Christian Collins' GeneralUser GS 2.0.3
(https://github.com/mrbumpy409/GeneralUser-GS, revision 684543d).
Only the performances, not the sample library, are distributed with the game.
"""

import argparse
from pathlib import Path
import random
import subprocess
import tempfile

import mido
import numpy as np
import pyloudnorm
import soundfile as sf

RATE = 44100
PPQ = 960
OUT = Path(__file__).resolve().parents[1] / "assets/sounds/music"


class Score:
    def __init__(self, bpm, length):
        self.tempo = mido.bpm2tempo(bpm)
        self.length = length  # quarter notes
        self.events = []

    def event(self, beat, channel, kind, **fields):
        self.events.append((round(beat * PPQ), mido.Message(kind, channel=channel, **fields)))

    def patch(self, ch, program, volume, pan, room):
        self.event(0, ch, "program_change", program=program)
        for cc, value in [(7, volume), (10, pan), (91, room)]:
            self.event(0, ch, "control_change", control=cc, value=value)

    def note(self, ch, at, pitch, length, velocity):
        self.event(at, ch, "note_on", note=pitch, velocity=velocity)
        self.event(min(self.length, at + length), ch, "note_off", note=pitch)

    def save(self, path):
        midi = mido.MidiFile(type=0, ticks_per_beat=PPQ)
        track = midi.add_track()
        track.append(mido.MetaMessage("set_tempo", tempo=self.tempo))
        last = 0
        for tick, msg in sorted(self.events, key=lambda pair: pair[0]):
            track.append(msg.copy(time=tick-last))
            last = tick
        midi.save(path)


# Each tuple is an onset, a MIDI note and its sung length in quarter notes.
RIDGE = [
    [(.5,69,.72),(1.5,74,.95),(2.5,73,.43)], [(0,69,1.30),(1.5,66,.85)],
    [(.5,66,.45),(1,69,.45),(1.5,71,1.28)], [(0,69,.92),(1,67,1.65)],
    [(0,66,1.37),(1.5,62,.92),(2.5,64,.41)], [(0,67,.90),(1,71,1.55)],
    [(.5,69,.78),(1.5,64,1.30)], [(0,62,1.75)],
]
ANSWER = [
    [(0,74,1.38),(1.5,78,.92),(2.5,76,.40)], [(0,74,.75),(1,73,1.78)],
    [(0,71,1.42),(1.5,69,.45),(2,66,.82)], [(.5,67,.68),(1.5,74,1.24)],
    [(0,73,1.32),(1.5,69,1.28)], [(0,67,.92),(1,64,.45),(1.5,62,1.26)],
    [(.5,64,.68),(1.5,69,.90),(2.5,73,.38)], [(0,74,2.40)],
]


def mountain_theme():
    s = Score(82, 24*3)
    s.patch(0, 0, 99, 65, 42)   # grand piano
    s.patch(1, 24, 94, 44, 31)  # nylon strings
    s.patch(2, 42, 94, 77, 42)  # solo cello
    chords = [(50,57,64,66),(49,57,61,64),(47,54,59,62),(43,55,59,62),
              (42,54,57,62),(40,55,59,64),(45,57,62,64),(50,57,62,66)]
    for bar in range(24):
        b = bar*3
        root, low, mid, high = chords[bar%8]
        middle = 8 <= bar < 16
        # Cello takes the second verse; the piano leaves space between its answers.
        line = (ANSWER if middle else RIDGE)[bar%8]
        if bar >= 20:
            line = [ [(0,78,1.3),(1.5,76,.90),(2.5,74,.38)],
                     [(0,71,1.32),(1.5,67,1.26)], [(.5,69,.72),(1.5,73,1.30)],
                     [(0,74,2.15)] ][bar-20]
        for i, (offset, pitch, length) in enumerate(line):
            s.note(2 if middle else 0, b+offset, pitch-(12 if middle else 0), length,
                   (82 if middle else 74) + (4 if i == 0 else -i))
        for i,(offset,pitch) in enumerate([(0,root),(.51,mid),(1.03,high),(1.51,low),(2.05,mid),(2.53,high)]):
            if bar%4==3 and i>=4: continue
            s.note(1,b+offset,pitch,.87 if i%3==0 else .66,[70,55,60,66,57,51][i])
        if middle:
            s.note(0,b+1.52,high+12,.84,58)
            if bar%2==0: s.note(0,b+2.51,mid+12,.41,51)
        elif bar>=4:
            s.note(2,b+.04,root,2.35 if bar%4!=3 else 1.65,61+(bar%3)*3)
    return s


HOOK = [
    [(0,71,1.38),(1.5,74,.44),(2,76,1.80)], [(0,79,.70),(.75,78,.68),(1.5,76,2.18)],
    [(.5,74,.44),(1,71,.96),(2,69,.44),(2.5,71,1.18)], [(0,69,2.12),(2.5,66,.42),(3,69,.75)],
    [(0,71,.68),(.75,74,.62),(1.5,76,1.26),(3,79,.78)], [(0,81,1.38),(1.5,79,.42),(2,76,1.72)],
    [(0,74,.9),(1,71,.43),(1.5,74,1.38),(3,78,.76)], [(0,76,2.68)],
]


def lockbreaker():
    s = Score(154, 32*4)
    rng = random.Random(263)
    s.patch(0, 30, 89, 23, 8)    # left: distorted rhythm
    s.patch(1, 29, 91, 106, 9)   # right: open overdrive voicings
    s.patch(2, 34, 104, 64, 5)   # picked bass
    s.patch(3, 29, 105, 60, 25)  # sustained lead with whole-step bends
    s.patch(4, 28, 94, 45, 4)    # damped low strings
    s.patch(9, 0, 112, 64, 13)   # acoustic kit
    for bar in range(32):
        b = bar*4
        chorus = 8 <= bar < 16 or bar >= 24
        half = 16 <= bar < 20
        root = ([40,36,43,38,40,36,43,38] if chorus else
                [40,40,36,38,40,43,36,38])[bar%8]
        hits = ([(0,1.38),(1.5,.39),(2,1.32),(3.5,.42)] if chorus else
                [(0,1.41),(2.75,.42),(3.5,.35)] if half else
                [(0,.36),(.75,.17),(1,.33),(1.5,.18),(2,.65),(3,.24),(3.5,.34)])
        if bar in (7,23,31): hits = [(0,.68),(1,.38),(1.5,.38),(2,.35)]
        for i,(off,length) in enumerate(hits):
            pitch = root + (3 if not chorus and not half and bar%2==0 and off==3 else 0)
            velocity = (105 if i==0 else 90) + rng.randrange(-3,4)
            # Strum across the fifth, with a separately picked right-hand take.
            for ch, lag in ((0,.004),(1,.031+rng.random()*.012)):
                for k,interval in enumerate((0,7,12) if chorus else (0,7)):
                    s.note(ch,b+off+lag+k*.014,pitch+interval,length,velocity-k*5)
            if length<.40: s.note(4,b+off+.009,pitch,.14,102)
        for step in range(8):
            if (half and step not in (0,3,5,7)) or (bar%8==7 and step>=6): continue
            pitch = root-12 + (7 if step==6 and bar%2 else 0)
            s.note(2,b+step*.5,pitch,.68 if half else .43,105 if step%2==0 else 92)
        kicks = (0,1.5,2.75) if half else (0,.75,2,2.5) if bar%2==0 else (0,1.5,2,3.5)
        for off in kicks: s.note(9,b+off,36,.12,112 if off in (0,2) else 96)
        for off in ((2,) if half else (1,3)): s.note(9,b+off+.012,38,.16,118)
        if bar%4==2: s.note(9,b+2.77,38,.09,48)
        for i in range(8 if not half else 4):
            off = i*(1 if half else .5)
            if bar%4==3 and off>=3: continue
            metal = 51 if chorus else 46 if i==7 else 42
            s.note(9,b+off+.008,metal,.32, (83 if i%2==0 else 62)+rng.randrange(-5,6))
        if bar in (0,4,8,12,16,20,24,28): s.note(9,b,49,.75,100)
        if bar%4==3:
            for i,d in enumerate((38,48,47,43) if bar%8==7 else (38,38)):
                s.note(9,b+3+i*(.25 if bar%8==7 else .5),d,.13,85+i*8)
        if chorus:
            for off,key,length in HOOK[bar%8]:
                bend = length>1 and bar%4==0
                at = b+off+.014
                s.event(at,3,"pitchwheel",pitch=-3100 if bend else 0)
                if bend:
                    for j in range(1,7): s.event(at+j*.037,3,"pitchwheel",pitch=round(-3100*(1-j/6)))
                s.note(3,at,key,length,106)
        elif half or 20 <= bar < 24:
            s.note(3,b+.51,root+24,2.15 if half else 1.0,90)
            if not half: s.note(3,b+2.49,[71,74,76,78][bar-20],1.18,98)
    return s


def render(score, path, bank, target):
    with tempfile.TemporaryDirectory() as d:
        midi, wave = Path(d)/"cue.mid", Path(d)/"cue.wav"
        score.save(midi)
        subprocess.run(["fluidsynth","-ni","-q","-C","0","-R","1","-g","0.50","-r",str(RATE),
                        "-T","wav","-O","float","-F",str(wave), str(bank),str(midi)], check=True)
        audio, rate = sf.read(wave)
    count = round(score.length*score.tempo/1e6*rate)
    if len(audio)<count:
        audio = np.pad(audio, ((0,count-len(audio)),(0,0)))
    mix = audio[:count].copy()
    tail = audio[count:count+min(count,rate*3)].copy()
    if len(tail):
        tail *= np.clip(np.arange(len(tail))[::-1]/(rate*.05),0,1)[:,None]
        mix[:len(tail)] += tail
    loudness = pyloudnorm.Meter(rate).integrated_loudness(mix)
    gain = min(10**((target-loudness)/20), .79/np.max(np.abs(mix)))
    sf.write(path, mix*gain, rate, subtype="VORBIS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("soundfont", type=Path)
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    render(mountain_theme(), OUT/"main_menu.ogg", args.soundfont, -18)
    render(lockbreaker(), OUT/"keepers.ogg", args.soundfont, -15)
