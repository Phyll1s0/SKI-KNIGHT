# /// script
# dependencies = ["mido==1.3.3", "numpy>=2", "soundfile>=0.13", "scipy>=1.14", "pyloudnorm==0.1.1"]
# ///
"""Render the guardian cues: uv run render_feature_music.py /path/to/GeneralUser-GS.sf2

Use FluidSynth on PATH and S. Christian Collins' GeneralUser GS 2.0.3
(https://github.com/mrbumpy409/GeneralUser-GS, revision 684543d).
Only the performances, not the sample library, are distributed with the game.
"""

import argparse
import random
import subprocess
import tempfile
from pathlib import Path

import mido
import numpy as np
import soundfile as sf
from scipy import signal
from trail_atmospheres import RATE, master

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
        active = set()
        for tick, msg in sorted(self.events, key=lambda pair: pair[0]):
            # A retrigger on the same MIDI key can cut the next note short.
            if msg.type == "note_on":
                key = (msg.channel, msg.note)
                if key in active:
                    raise ValueError(f"Overlapping channel/key {key} at beat {tick / PPQ:g}")
                active.add(key)
            elif msg.type == "note_off":
                active.remove((msg.channel, msg.note))
            track.append(msg.copy(time=tick - last))
            last = tick
        midi.save(path)


# fmt: off
HOOK = [
    [(0,71,1.38),(1.5,74,.44),(2,76,1.80)], [(0,79,.70),(.75,78,.68),(1.5,76,2.18)],
    [(.5,74,.44),(1,71,.96),(2,69,.44),(2.5,71,1.18)], [(0,69,2.12),(2.5,66,.42),(3,69,.75)],
    [(0,71,.68),(.75,74,.62),(1.5,76,1.26),(3,79,.78)], [(0,81,1.38),(1.5,79,.42),(2,76,1.72)],
    [(0,74,.9),(1,71,.43),(1.5,74,1.38),(3,78,.76)], [(0,76,2.68)],
]
# fmt: on


def lockbreaker(rage=False):
    s = Score(154, 32 * 4)
    rng = random.Random(263)
    s.patch(0, 30, 87, 28, 8)  # left: distorted rhythm
    s.patch(1, 29, 86, 101, 9)  # right: open overdrive voicings
    s.patch(2, 34, 94, 64, 5)  # picked bass
    s.patch(3, 29, 99, 60, 19)  # sustained lead with a scooped attack
    s.patch(4, 28, 94, 45, 4)  # damped low strings
    s.patch(9, 0, 103, 64, 10)  # acoustic kit
    if rage:
        s.patch(5, 30, 83, 89, 14)
    for bar in range(32):
        b = bar * 4
        chorus = 8 <= bar < 16 or bar >= 24
        half = 16 <= bar < 20
        root = ([40, 36, 43, 38, 40, 36, 43, 38] if chorus else [40, 40, 36, 38, 40, 43, 36, 38])[bar % 8]
        hits = (
            [(0, 1.38), (1.5, 0.39), (2, 1.32), (3.5, 0.42)]
            if chorus
            else [(0, 1.41), (2.75, 0.42), (3.5, 0.35)]
            if half
            else [(0, 0.36), (0.75, 0.17), (1, 0.33), (1.5, 0.18), (2, 0.65), (3, 0.24), (3.5, 0.34)]
        )
        if bar in (7, 23, 31):
            hits = [(0, 0.68), (1, 0.38), (1.5, 0.38), (2, 0.35)]
        for i, (off, length) in enumerate(hits):
            pitch = root + (3 if not chorus and not half and bar % 2 == 0 and off == 3 else 0)
            velocity = (105 if i == 0 else 90) + rng.randrange(-3, 4)
            # Strum across the fifth, with a separately picked right-hand take.
            for ch, lag in ((0, 0.004), (1, 0.031 + rng.random() * 0.012)):
                if ch == 1 and length < 0.38:
                    continue
                for k, interval in enumerate((0, 7, 12) if chorus and ch == 1 else (0, 7)):
                    s.note(ch, b + off + lag + k * 0.014, pitch + interval, length, velocity - k * 5)
            if length < 0.23:
                s.note(4, b + off + 0.009, pitch, 0.14, 86)
        for step in range(8):
            if (half and step not in (0, 3, 5, 7)) or (bar % 8 == 7 and step >= 6):
                continue
            if chorus and step in (1, 5):
                continue
            pitch = root - 12 + (7 if step == 6 and bar % 2 else 0)
            sustain = (half and step != 7) or (chorus and step in (0, 4))
            s.note(2, b + step * 0.5, pitch, 0.82 if sustain else 0.43, 102 if step % 2 == 0 else 87)
        kicks = (0, 1.5, 2.75) if half else (0, 0.75, 2, 2.5) if bar % 2 == 0 else (0, 1.5, 2, 3.5)
        for off in kicks:
            s.note(9, b + off, 36, 0.12, 112 if off in (0, 2) else 96)
        for off in (2,) if half else (1, 3):
            if off == 3 and bar % 4 == 3:
                continue  # The fill carries its own downbeat.
            s.note(9, b + off + 0.012, 38, 0.16, 118)
        if bar % 4 == 2:
            s.note(9, b + 2.77, 38, 0.09, 48)
        for i in range(4 if half or chorus else 8):
            off = i * (1 if half or chorus else 0.5)
            if bar % 4 == 3 and off >= 3:
                continue
            metal = 51 if chorus else 46 if i == 7 else 42
            s.note(9, b + off + 0.008, metal, 0.32, (73 if i % 2 == 0 else 54) + rng.randrange(-5, 6))
        if bar % 8 == 0:
            s.note(9, b, 49, 0.65, 89)
        if bar % 4 == 3:
            for i, d in enumerate((38, 48, 47, 43) if bar % 8 == 7 else (38, 38)):
                s.note(9, b + 3 + i * (0.25 if bar % 8 == 7 else 0.5), d, 0.13, 108 if i == 0 else 85 + i * 8)
        if chorus:
            for off, key, length in HOOK[bar % 8]:
                bend = length > 1 and bar % 4 == 0
                at = b + off + 0.014
                s.event(at, 3, "pitchwheel", pitch=-3100 if bend else 0)
                if bend:
                    for j in range(1, 7):
                        s.event(at + j * 0.037, 3, "pitchwheel", pitch=round(-3100 * (1 - j / 6)))
                s.note(3, at, key, length, 106)
        elif half or 20 <= bar < 24:
            s.note(3, b + 0.51, root + 24, 2.15 if half else 1.0, 90)
            if not half:
                s.note(3, b + 2.49, [71, 74, 76, 78][bar - 20], 1.18, 98)
        if rage:
            # Move the hook into the verse. The lead keeps the chorus to itself.
            if not chorus and not half and bar < 16:
                for off, key, length in HOOK[bar % 8]:
                    s.note(5, b + off + 0.035, key - 12, length * 0.88, 93)
            if not half:
                for off in (0.25, 2.25, 3.75):
                    s.note(9, b + off, 36, 0.10, 95)
                if bar % 4 == 0:
                    s.note(9, b + 2.02, 43, 0.22, 93)
    return s


def starfrost(rage=False):
    # In 6/8 the paws fall on 1 and 4. Leave a half-bar of snow at each turn.
    s = Score(112, 32 * 3)
    s.patch(0, 45, 94, 42, 16)  # pizzicato
    s.patch(1, 41, 98, 68, 29)  # viola
    s.patch(2, 43, 90, 62, 20)
    s.patch(3, 42, 93, 72, 22)
    s.patch(4, 44, 74, 36, 21)
    s.patch(9, 0, 86, 65, 13)
    # fmt: off
    stalk = [
        [(0,59,.79),(1,64,1.31),(2.46,62,.38)],[(0,59,1.06),(1.53,55,.86)],
        [(.51,55,.40),(1.02,59,.47),(1.54,60,1.13)],[(0,59,.87),(1.01,54,.46)],
        [(0,57,.97),(1,60,.37),(1.52,64,1.21)],[(.49,62,.78),(1.48,59,1.17)],
        [(.01,57,.65),(1.02,54,1.53)],[(0,51,.52),(.67,54,.36),(1.09,52,.56)],
    ]
    # fmt: on
    roots = (40, 40, 36, 35, 33, 36, 38, 35)
    for bar in range(32):
        b = 3 * bar
        r = roots[bar % 8]
        crouch = bar % 4 == 3
        close = 8 <= bar < 16
        steps = [(0, 0), (1.5, 7)] if close else [(0, 0), (0.98, 7), (1.5, 12), (2.49, 7)]
        if crouch:
            steps = [(0, 0), (0.51, 7)]
        for off, k in steps:
            s.note(0, b + off, r + 12 + k, 0.24 if off == 0 else 0.16, 87 if off in (0, 1.5) else 68)
        s.note(2, b + 0.03, r, 1.31 if crouch else 2.38, 77 if not close else 65)
        for off, key, length in stalk[bar % 8]:
            # The low and high lines answer each other rather than doubling.
            cello = close or (bar >= 24 and bar % 2)
            s.note(
                3 if cello else 1,
                b + off + 0.025,
                key - (12 if cello else 0),
                length,
                82 if off < 0.4 else 77,
            )
        if not close and bar % 2 == 0:
            s.note(9, b + 1.51, 41, 0.22, 78)
        if rage:
            if bar % 2 == 1:
                s.note(4, b + 0.08, r + 19, 1.22 if crouch else 2.55, 68)
            for off in (0, 0.5, 1) if crouch else (0, 1, 1.5, 2.25, 2.51):
                s.note(9, b + off, 36 if off in (0, 1.5) else 45, 0.13, 100 if off == 0 else 77)
    return s


def diehammer(rage=False):
    # Five beats per stroke: three to lift the die, two to let it fall.
    s = Score(105, 24 * 5)
    s.patch(0, 57, 96, 54, 17)
    s.patch(1, 33, 89, 64, 7)
    s.patch(2, 14, 75, 83, 46)
    s.patch(3, 43, 94, 41, 17)
    s.patch(4, 30, 96, 87, 9)
    s.patch(9, 0, 99, 64, 15)
    for bar in range(24):
        b = 5 * bar
        r = (38, 38, 34, 36, 38, 41, 36, 33)[bar % 8]
        hollow = 8 <= bar < 12
        for off, interval, length in [(0, 0, 1.52), (2, 7, 0.42), (3, 0, 1.28)]:
            if not hollow or off != 2:
                s.note(1, b + off, r + interval, length, 98 if off != 2 else 74)
        s.note(3, b + 0.045, r + 12, 2.38 if bar % 2 == 0 else 1.22, 73)
        if bar % 2:
            # A suspended fourth coming to rest under the die.
            for off, k, dur in [(0.06, 17, 0.83), (1.03, 15 if bar % 8 == 1 else 16, 0.80), (2.04, 12, 1.34)]:
                s.note(0, b + off, r + k, dur, 86)
        elif not hollow:
            s.note(0, b + 0.11, r + 7, 1.89, 82)
            s.note(0, b + 3.03, r + 12, 1.12, 93)
        if bar % 4 == 0 or (hollow and bar % 2 == 0):
            s.note(2, b + 3.13, r + 24, 1.76, 71)
        for off, drum, vol in [
            (0, 36, 112),
            (1.52, 45, 72),
            (2, 43, 93),
            (3, 36, 116),
            (3.03, 40, 96),
            (4, 41, 73),
        ]:
            if not hollow or off in (0, 3, 3.03):
                s.note(9, b + off, drum, 0.21, vol)
        if rage:
            for off in (0, 0.74, 1.5, 2.27, 3, 4):
                if bar % 4 == 3 and off > 3:
                    continue
                for k in (0, 7):
                    s.note(
                        4, b + off + 0.013 * k / 7, r + k, 0.76 if off == 3 else 0.29, 100 if not k else 91
                    )
            for off in (2.5, 4.51):
                s.note(9, b + off, 36, 0.11, 92)
            if bar % 2 == 0:
                s.note(9, b + 3.01, 51, 0.36, 80)
    return s


def crownless(rage=False):
    # The hearth's D-E-F#-D-B phrase returns in minor. The organ falls
    # silent when the choir enters; the guitars take the same pulse in phase two.
    s = Score(84, 24 * 4)
    s.patch(0, 19, 90, 48, 39)
    s.patch(1, 42, 99, 69, 27)
    s.patch(2, 43, 86, 62, 17)
    s.patch(3, 47, 102, 54, 29)
    s.patch(4, 52, 88, 79, 35)
    s.patch(5, 30, 96, 25, 11)
    s.patch(6, 29, 90, 100, 10)
    s.patch(9, 0, 99, 64, 13)
    # fmt: off
    call = [
        [(.16,62,2.91)],[(0,64,1.12),(1.47,65,2.27)],
        [(.07,62,1.96),(2.44,58,1.34)],[(.16,57,1.23),(1.86,64,1.71)],
        [(0,65,1.48),(1.52,69,.83),(2.55,67,1.28)],[(.06,65,2.18),(2.51,62,.78)],
        [(.17,63,1.73),(2.07,58,1.55)],[(0,57,.98),(1.22,61,1.57)],
    ]
    # fmt: on
    for bar in range(24):
        b = 4 * bar
        r = (38, 36, 34, 33, 38, 34, 39, 33)[bar % 8]
        hush = 8 <= bar < 12
        fall = bar % 8 == 7
        length = 2.73 if fall else 3.66
        choir = 8 <= bar < 16 or bar % 4 == 2
        for k in (0, 7):
            s.note(
                4 if choir else 0,
                b + 0.09 + k * 0.004,
                r + (24 if choir else 12) + k,
                length,
                (67 if rage else 75) - k,
            )
        s.note(2, b, r, length - 0.13, 82)
        for off, key, dur in call[bar % 8]:
            s.note(1, b + off, key - (12 if 8 <= bar < 16 else 0), dur, 93 if bar >= 16 else 85)
        s.note(3, b, 38 if bar % 4 == 0 else r, 0.87, 97)
        if not hush:
            s.note(3, b + 2.53, r + 7, 0.68, 72)
        if rage:
            # One weighted 3+3+2 figure instead of a constant wall of eighths.
            for off in (0, 1.5, 3) if hush else (0, 0.52, 1.5, 2.01, 2.53, 3, 3.51):
                if fall and off > 2.6:
                    continue
                accent = off in (0, 1.5, 3)
                for ch, lag in ((5, 0.0), (6, 0.028)):
                    if ch == 6 and not accent:
                        continue
                    for k in (0, 7):
                        s.note(
                            ch,
                            b + off + lag + 0.012 * k / 7,
                            r + k,
                            0.46 if accent else 0.21,
                            101 if accent else 83,
                        )
            for off in (0, 1.5, 3) if hush else (0, 0.26, 1.5, 2.52, 3, 3.51):
                if not fall or off < 3:
                    s.note(9, b + off, 36, 0.17, 105)
            for off in (2,) if hush else (1, 3):
                s.note(9, b + off + 0.013, 38, 0.23, 109)
            if bar % 4 == 0:
                s.note(9, b, 49, 0.64, 89)
            if not hush:
                for i in range(4):
                    s.note(9, b + i, 51, 0.26, 70 if i % 2 == 0 else 56)
    return s


def white_night(rage=False):
    # The last five notes of the crown, played backwards in the left hand.
    # Both prints follow exactly the same rubato at the end of each phrase.
    s = Score(120, 32 * 4)
    s.patch(0, 0, 91, 56, 39)  # piano
    s.patch(1, 42, 104, 75, 28)  # cello
    s.patch(2, 48, 76, 45, 38)  # bowed reply
    s.patch(3, 43, 94, 62, 16)
    s.patch(4, 47, 105, 68, 26)
    s.patch(5, 29, 80, 30, 12)
    s.patch(6, 30, 76, 100, 13)
    s.patch(7, 52, 72, 61, 53)
    s.patch(9, 0, 89, 64, 12)
    roots = (38, 34, 36, 33, 38, 41, 39, 33)
    line = ((58, 62, 65), (64, 62, 57), (55, 60, 64), (61, 57, 52),
            (53, 57, 62), (65, 69, 67), (63, 58, 55), (57, 61, 64))
    for bar in range(32):
        b, chord = bar * 4, bar % 8
        root, reply = roots[chord], line[chord]
        answer = 8 <= bar < 16 or bar >= 24
        # The missing fourth beat is where the sword or the bell can answer.
        release = chord in (3, 7)
        for j, (beat, length) in enumerate(((0, 1.63), (2, .54), (2.75, .55))):
            v = 74 if j == 0 else 58
            pitch = reply[j]
            s.note(0, b + beat + .014, pitch + (12 if answer else 0), length, v)
            if not answer or chord in (0, 4):
                s.note(1, b + beat, pitch - 12, length, v + 12)
        s.note(3, b, root, 2.80 if release else 3.75, 84)
        s.note(2, b + .11, root + 19, 2.54 if release else 3.47, 65)
        if answer:
            s.note(2, b + .09, root + 12, 2.72, 71)
            s.note(7, b + .18, reply[0], 2.5 if release else 3.60, 60)
        else:
            for beat in (.76, 1.5, 2.52):
                s.note(0, b + beat, root + 12, .36, 49)
        s.note(4, b, root, 1.2, 77)
        if chord in (1, 5, 7):
            s.note(4, b + 2, root + 7, .72, 69)
        if not rage:
            continue
        for beat in (0, .75, 1.5, 2.5, 3.25, 3.75):
            if release and beat >= 3:
                continue
            accent = beat in (0, 1.5, 3.25)
            for ch, lag in ((5, .0), (6, .018)):
                for pitch in (root, root + 7):
                    s.note(ch, b + beat + lag, pitch, .42 if accent else .20, 85 if accent else 64)
            s.note(9, b + beat, 36, .18, 103 if accent else 78)
        s.note(9, b + 2.01, 38, .21, 99)
        if chord == 0:
            s.note(9, b, 49, .61, 68)
        for half in range(6 if release else 8):
            s.note(9, b + half * .5, 42, .12, 49 if half % 2 else 67)
        if release:
            for i in range(3):
                s.note(9, b + 3 + .28 * i, (47, 45, 41)[i], .22, 76 + 7 * i)
    return s


def perform(score, bank):
    with tempfile.TemporaryDirectory() as d:
        midi, wave = Path(d) / "cue.mid", Path(d) / "cue.wav"
        score.save(midi)
        subprocess.run(
            [
                "fluidsynth",
                "-ni",
                "-q",
                "-C",
                "0",
                "-R",
                "1",
                "-g",
                "0.50",
                "-r",
                str(RATE),
                "-T",
                "wav",
                "-O",
                "float",
                "-F",
                str(wave),
                str(bank),
                str(midi),
            ],
            check=True,
        )
        audio, rate = sf.read(wave)
    count = round(score.length * score.tempo / 1e6 * rate)
    if len(audio) < count:
        audio = np.pad(audio, ((0, count - len(audio)), (0, 0)))
    return audio, count, rate


def render(score, path, bank, target):
    audio, count, rate = perform(score, bank)
    mix = audio[:count].copy()
    tail = audio[count : count + min(count, rate * 3)].copy()
    if len(tail):
        tail *= np.clip(np.arange(len(tail))[::-1] / (rate * 0.05), 0, 1)[:, None]
        mix[: len(tail)] += tail
    # Prime the filters from the tail so that a bass note straddling the loop
    # doesn't produce a click. Keep the attack channel clear above the cymbals.
    band = signal.butter(2, (39, 7300), btype="bandpass", fs=rate, output="sos")
    mix = signal.sosfilt(band, np.concatenate((mix[-rate:], mix)), axis=0)[rate:]
    master(mix, target, path)


def peal():
    # The old bell answers in the rhythm of the four locks. The duet takes
    # beat 5; let the resonance decay over it instead of printing a second kit.
    s = Score(120, 7)
    s.patch(0, 42, 94, 48, 35)
    s.patch(1, 47, 93, 65, 20)
    s.patch(2, 48, 85, 80, 38)
    for beat, pitch, length in [(1, 38, 1.85), (3, 45, .6), (3.75, 41, .64)]:
        s.note(0, beat, pitch, length, 89)
        s.note(1, beat, pitch, length, 82)
        s.note(2, beat + .03, pitch + 12, length, 72)
    for i, pitch in enumerate([48, 50, 52, 49]):
        s.note(0, 4.5 + i * .125, pitch, .107, 62 + 6 * i)
    return s


def inhale():
    s = Score(120, 12)
    s.patch(0, 43, 97, 55, 25)  # basses
    s.patch(1, 47, 93, 66, 24)
    s.patch(2, 48, 85, 88, 51)
    s.patch(3, 52, 84, 40, 51)  # distant voices
    s.patch(4, 60, 96, 67, 26)  # horns
    # The D pedal gives way under the same long / short / short figure.
    for beat, dur, pitch, v in [(1.5, 2.74, 38, 46), (4.5, .88, 34, 63), (5.5, .86, 33, 78)]:
        s.note(0, beat, pitch, dur, v + 6)
        s.note(1, beat, pitch, min(dur, .59), v)
    for i, pitch in enumerate([50, 53, 57, 62]):
        s.note(3, 3.25 + i * .55, pitch, 4.6 - i * .55, 52 + 6 * i)
    for i, pitch in enumerate([38, 41, 45, 46, 48, 49]):
        s.note(2, 5 + i * .5, pitch, .44, 60 + i * 6)
    for i in range(11):
        s.note(1, 6 + i * .1875, 40 - i % 2 * 7, .155, 43 + 4 * i)
    # A held breath, then the ice opens on beat 9. Leave the high register
    # to the falling snow and the piano in white_night_rise.
    for i, pitch in enumerate([38, 45, 50]):
        s.note(4, 9 + i * .014, pitch, 1.68, 87 - i * 7)
    s.note(3, 9, 57, 1.8, 72)
    return s


def daybreak():
    # Unwind the four descending tones from the storm, without the drums.
    # The teacher is already sliding in when the open fifth rings out.
    s = Score(120, 9)
    s.patch(0, 0, 99, 57, 46)
    s.patch(1, 42, 80, 70, 35)
    s.patch(2, 48, 71, 74, 49)
    s.patch(3, 46, 68, 50, 38)
    for t, p, v in [(.7, 50, 67), (1.33, 57, 58), (2.27, 62, 61), (3.0, 64, 46), (3.4, 69, 49)]:
        s.note(0, t, p, 7.4 - t, v)
        s.note(3, t + .036, p, 5.0 - t, v - 16)
    s.note(1, .35, 38, 4.65, 51)
    for t, p in [(1.2, 45), (1.65, 52), (2.3, 57), (3.35, 62)]:
        s.note(2, t, p, 6.15 - t, 46)
    return s


def facet(path):
    # A short, rounded knock on ice, not another bell at each parry.
    t = np.arange(round(.56 * RATE)) / RATE
    x = np.zeros_like(t)
    for detune, gain, decay in [(1, .7, 12), (1.49, .5, 17), (2.05, .25, 21), (3.71, .09, 28)]:
        phase = 2 * np.pi * 196 * detune * (t + .0025 * (1 - np.exp(-45*t)))
        x += gain * np.sin(phase) * np.exp(-t * decay)
    hiss = np.random.default_rng(781).standard_normal(len(t))
    hiss = signal.sosfilt(signal.butter(2, (210, 2100), btype="bandpass", fs=RATE, output="sos"), hiss)
    x += hiss * (.7 * np.exp(-t * 42) + .32 * np.exp(-np.abs(t-.066) * 73))
    x *= (1 - np.exp(-t * 380)) * np.clip((t[-1] - t)/.08, 0, 1)
    master(np.column_stack((x, x)), -19.5, path)


def render_bridge(name, path, bank):
    ringing = name == "white_night_peal"
    if name == "white_night_facet":
        facet(path)
        return
    if name == "white_night_daybreak":
        audio, count, _ = perform(daybreak(), bank)
        mix = audio[:count].copy()
        t = np.arange(count) / RATE
        target = -16.9
    elif name == "white_night_fault":
        t = np.arange(6 * RATE) / RATE
        # A stereo rush of displaced air over a narrow, centred rock fall.
        rng = np.random.default_rng(780)
        def wind(lo, hi):
            band = signal.butter(2, (lo, hi), btype="bandpass", fs=RATE, output="sos")
            w = signal.sosfilt(band, rng.standard_normal((len(t), 2)), axis=0)
            return w / w.std()

        air = np.interp(t, [0, .45, 1.9, 2.85, 4, 4.26, 4.5, 4.58, 5.9],
                       [0, 0, .20, .34, .63, 0, 0, .88, 0])
        mix = wind(126, 1080) * air[:, None] * .42
        rock = wind(43, 146).mean(axis=1)
        for at, size in [(.14, .31), (1.42, .53), (2.47, .67), (3.3, .49), (4.5, 1.0)]:
            age = np.maximum(t - at, 0)
            env = (1 - np.exp(-age * 85)) * np.exp(-3.7 * age)
            mix += (size * env * (rock + np.sin(2 * np.pi * (56 * age + 2.2 * (1 - np.exp(-age * 9))))))[:, None]
        target = -25.5
    else:
        audio, count, _ = perform(peal() if ringing else inhale(), bank)
        mix = audio[:count].copy()
        t = np.arange(count) / RATE
        if ringing:
            # Three soft bronze strikes with inharmonic, progressively shorter partials.
            for at, hz, sustain in [(.5, 146.83, 1.3), (1.5, 220, .48), (1.875, 174.61, .45)]:
                u = np.maximum(t - at, 0)
                for n, ratio in enumerate([.5, 1, 1.204, 1.502, 2.006, 2.718, 4.116]):
                    env = (1 - np.exp(-u * 144)) * np.exp(-u * (1.35 + n * .54) / sustain)
                    mix += (.037 * env * np.sin(2 * np.pi * hz * ratio * u) / (1 + .66 * n))[:, None]
        else:
            mix *= np.interp(t, [0, 4, 4.19, 4.498, 4.52], [1, 1, 0, 0, 1])[:, None]
        target = -19.4 if ringing else -18.5
    band = signal.butter(2, (38, 3750), btype="bandpass", fs=RATE, output="sos")
    mix = signal.sosfilt(band, mix, axis=0)
    mix *= np.clip((t[-1] - t) / .34, 0, 1)[:, None] ** 2
    master(mix, target, path)


DUELS = {
    "keepers": (lockbreaker, -17.8, -16.0),
    "starfrost": (starfrost, -18.7, -16.9),
    "diehammer": (diehammer, -18.4, -16.7),
    "crownless": (crownless, -17.7, -15.7),
    "white_night": (white_night, -18.5, -16.5),
}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("soundfont", type=Path)
    parser.add_argument("--out", type=Path, default=OUT)
    bridges = ["white_night_peal", "white_night_inhale", "white_night_fault",
               "white_night_facet", "white_night_daybreak"]
    cues = [key + suffix for key in DUELS for suffix in ("", "_rise")] + bridges
    parser.add_argument("--only", nargs="+", choices=cues)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for name in args.only or cues:
        if name in bridges:
            render_bridge(name, args.out / (name + ".ogg"), args.soundfont)
            continue
        factory, first, second = DUELS[name.removesuffix("_rise")]
        rage = name.endswith("_rise")
        score = factory(rage)
        print(name, len(score.events))
        render(score, args.out / (name + ".ogg"), args.soundfont, second if rage else first)
