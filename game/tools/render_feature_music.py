# /// script
# dependencies = ["mido==1.3.3", "numpy>=2", "soundfile>=0.13", "pyloudnorm==0.1.1"]
# ///
"""Render menu and guardian cues: uv run render_feature_music.py /path/to/GeneralUser-GS.sf2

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


def lockbreaker(rage=False):
    s = Score(154, 32*4)
    rng = random.Random(263)
    s.patch(0, 30, 89, 23, 8)    # left: distorted rhythm
    s.patch(1, 29, 91, 106, 9)   # right: open overdrive voicings
    s.patch(2, 34, 104, 64, 5)   # picked bass
    s.patch(3, 29, 105, 60, 25)  # sustained lead with whole-step bends
    s.patch(4, 28, 94, 45, 4)    # damped low strings
    s.patch(9, 0, 112, 64, 13)   # acoustic kit
    if rage: s.patch(5, 30, 90, 87, 14)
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
        if rage:
            # A harmonized answer to the lead; the double kick follows the shield break.
            for off,key,length in HOOK[bar%8]:
                s.note(5,b+off+.035,key-(5 if chorus else 12),length*.90,94)
            for off in (0.25,2.25,3.75):
                s.note(9,b+off,36,.10,90)
    return s


def starfrost(rage=False):
    # A six-beat stalk. The F rubbing against the E pedal matters more than the metre.
    s = Score(116,24*3)
    s.patch(0,45,102,39,18)  # abruptly damped plucks
    s.patch(1,41,101,65,29)  # viola, not a bright woodwind
    s.patch(2,43,99,59,18)
    s.patch(3,42,94,78,24)
    s.patch(4,44,90,31,18)   # tremolo only when the chase closes in
    s.patch(9,0,94,65,15)
    phrases = [
        [(0,65,1.12),(1.75,64,.62)], [(.5,59,.42),(1.25,58,1.20)],
        [(.75,60,.68),(1.55,59,.91)], [(0,53,1.35)],
        [(0,64,.71),(1,65,.32),(1.5,68,.95)], [(.75,67,.86),(2,63,.56)],
        [(.25,60,1.12),(1.75,59,.47)], [(0,53,.63),(1.25,52,.64)],
    ]
    for bar in range(24):
        b = 3*bar
        root = (40,40,41,40,36,39,35,40)[bar%8]
        steps = [(0,0),(.75,7),(1.5,1),(2.25,0)] if bar%2==0 else [(.25,0),(1.25,6),(1.75,7)]
        if bar%4==3: steps = [(0,0),(.75,1)]  # the gap before the lunge
        for off,k in steps: s.note(0,b+off,root+12+k,.18,96 if k==0 else 77)
        s.note(2,b+.02,root,1.45 if bar%4==3 else 2.54,79)
        for off,key,dur in phrases[bar%8]:
            s.note(3 if 8<=bar<16 else 1,b+off,key-(5 if 8<=bar<16 else 0),dur,87)
        if bar%2==0: s.note(9,b+.76,41,.21,84)
        if rage:
            s.note(4,b+.12,root+25,1.30 if bar%4==3 else 2.57,85)
            for off in ((0,.5,1) if bar%4==3 else (0,.5,1.5,1.75,2.5)):
                s.note(9,b+off,36 if off in (0,1.5) else 45,.13,98 if off==0 else 76)
    return s


def diehammer(rage=False):
    # Five beats per stroke: three to lift the die, two to let it fall.
    s = Score(106,16*5)
    s.patch(0,57,103,57,21)  # trombone
    s.patch(1,35,99,64,9)   # fretless bass
    s.patch(2,14,86,92,46)   # tubular bell, allowed to decay
    s.patch(3,43,92,31,16)   # contrabass
    s.patch(4,30,98,81,11)
    s.patch(9,0,114,64,20)
    for bar in range(16):
        b = 5*bar
        r = (38,38,41,39,38,36,39,37)[bar%8]
        for off,interval,length in [(0,0,1.23),(1.5,0,.34),(2,7,.45),(3,1,.77),(4,0,.62)]:
            s.note(1,b+off,r+interval,length,102)
            s.note(3,b+off+.02,r+interval+12,length*.83,92)
        for off,i,d in ([(.5,12,.7),(2,15,.65),(3,13,1.24)] if bar%2 else [(0,7,1.85),(3,6,.8)]):
            s.note(0,b+off,r+i,d,96)
        if bar%4 in (0,3): s.note(2,b+3,r+24,1.6,84)
        for off,drum,vol in [(0,36,112),(1.5,45,82),(2,43,98),(3,36,116),(3.02,40,101),(4,41,91)]:
            s.note(9,b+off,drum,.20,vol)
        if rage:
            for off in (0,.75,1.5,2.25,3,3.5,4.25):
                for k in (0,7): s.note(4,b+off,r+k,.27 if off!=3 else .44,104)
                s.note(9,b+off+.025,53,.14,80)
            for off in (2.5,4.5,4.75): s.note(9,b+off,36,.11,98)
    return s


def crownless(rage=False):
    # D pedal under Eb and Ab: the harmony closes in without changing tempo.
    s = Score(84,16*4)
    s.patch(0,19,95,48,40)   # cathedral organ
    s.patch(1,42,105,72,30)  # solo cello
    s.patch(2,43,101,60,20)
    s.patch(3,47,110,54,28)  # timpani
    s.patch(4,52,93,83,40)   # choir
    s.patch(5,30,94,28,11)
    s.patch(6,29,93,98,10)
    s.patch(7,48,98,73,22)
    s.patch(9,0,114,64,15)
    for bar in range(16):
        b = 4*bar
        r = (38,39,38,32,34,39,33,37)[bar%8]
        fifth = r+7
        for k in (r+12,fifth+12):
            s.note(0,b+.035,k,3.50 if bar%4!=3 else 2.45,75)
        s.note(2,b,38 if bar%4!=3 else 37,2.9,96)
        line = [(0,62,1.72),(2,63,.68),(3,57,.82)] if bar%2==0 else [(.5,56,1.32),(2,55,1.60)]
        for off,key,dur in line: s.note(1,b+off,key+(5 if 8<=bar<12 else 0),dur,92)
        for off,key,vel in ((0,38,105),(2.52,r+7,77)):
            s.note(3,b+off,key,.95,vel)
        if bar%4 in (1,3) or rage:
            s.note(4,b+.18,r+24,3.43,83 if rage else 63)
        if rage:
            for i in range(8):
                off = i*.5
                key = r + (1 if i==6 and bar%2 else 0)
                for ch,lag in ((5,0),(6,.026)):
                    for interval in (0,7): s.note(ch,b+off+lag,key+interval,.38 if i%3==0 else .23,101)
                s.note(7,b+off+.018,(r+24,fifth+24,r+25,fifth+24)[i%4],.29,91)
                s.note(9,b+off,51,.16,82 if i%2==0 else 62)
            for off in (0,.25,1.5,2,2.25,3.5): s.note(9,b+off,36,.13,108)
            for off in (1,3): s.note(9,b+off+.013,38,.16,114)
            if bar%4==0: s.note(9,b,49,.6,100)
    return s


def render(score, path, bank, target, *, lowpass_hz=None):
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
    if lowpass_hz:
        from scipy.signal import butter, sosfilt
        # Prime the filter with the loop's own tail, including the room reflections.
        filt = butter(2,lowpass_hz,fs=rate,output="sos")
        mix = sosfilt(filt,np.concatenate((mix[-rate:],mix)),axis=0)[rate:]
    loudness = pyloudnorm.Meter(rate).integrated_loudness(mix)
    gain = min(10**((target-loudness)/20), .79/np.max(np.abs(mix)))
    sf.write(path, mix*gain, rate, subtype="VORBIS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("soundfont", type=Path)
    cues = {"main_menu":(mountain_theme,-18), "keepers":(lockbreaker,-15),
            "starfrost":(starfrost,-17), "diehammer":(diehammer,-16), "crownless":(crownless,-17)}
    for name in ("keepers","starfrost","diehammer","crownless"):
        factory, _ = cues[name]
        cues[name+"_rise"] = (lambda f=factory: f(True),-15)
    parser.add_argument("--only", nargs="+", choices=cues)
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    for name in args.only or cues:
        factory, target = cues[name]
        render(factory(), OUT/(name+".ogg"), args.soundfont, target)
