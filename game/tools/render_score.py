# /// script
# dependencies = ["numpy>=2", "scipy>=1.14", "soundfile>=0.13", "pyloudnorm==0.1.1"]
# ///
"""Render the trail score and side variations: uv run game/tools/render_score.py /path/to/VCSL

Steinway B, concert and folk harps, bass recorder, marimba and vibes: VCSL, CC0.
https://github.com/sgossner/VCSL/tree/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e
Pass the checkout root or a flat folder of the named keys. --sources prints
their repository paths. No samples are downloaded by the game.
"""

import argparse
from pathlib import Path

from trail_atmospheres import (
    FOLK,
    HARP,
    PIANO,
    RATE,
    SOURCES,
    Take,
    master,
    room,
    source_file,
)
from trail_variations import LETTER, PASSES, crossing

# Two bells at the door. Each line is one four-beat bar: its real duration
# in seconds, the left hand, then the melody. Notes are (beat, MIDI pitch,
# sounding beats, touch). Leave the last beat empty at the end of each phrase.
# fmt: off
TITLE = [
    # A dotted skip up the D triad, then two steps home. Leave the
    # answering phrase alone over the held bass instead of filling the gaps.
    (3.62, [(.08,50,3.31,.37),(1.12,57,1.44,.19)],
           [(.38,62,.94,.61),(1.82,66,.41,.48),(2.35,69,1.24,.62)]),
    (3.35, [(0,43,3.43,.34),(1.04,50,1.85,.19)],
           [(.06,67,1.15,.56),(1.57,66,.36,.42),(2.10,62,1.52,.49)]),
    (3.20, [(0,40,3.42,.33),(1.02,47,1.45,.21)],
           [(.12,59,.93,.51),(1.61,62,.38,.45),(2.11,67,1.21,.58)]),
    (3.50, [(0,45,3.06,.36),(.98,52,1.75,.18)],
           [(.08,64,2.12,.57),(3.52,57,.37,.36)]),

    (3.08, [(0,50,2.87,.41),(1.02,57,1.73,.23)],
           [(.05,62,1.04,.67),(1.53,66,.37,.52),(2.06,69,1.16,.66)]),
    (3.11, [(0,43,3.28,.37),(1.07,50,1.70,.21)],
           [(.06,71,1.08,.59),(1.57,69,.37,.42),(2.08,67,1.38,.52)]),
    (3.16, [(0,45,3.17,.36),(.97,52,1.92,.21)],
           [(.04,64,1.12,.52),(1.54,66,.41,.44),(2.07,64,.64,.49),(3.03,61,.61,.40)]),
    (3.61, [(0,50,3.30,.33),(1.31,57,1.24,.18)],[(.08,62,2.43,.59)]),

    (3.28, [(0,42,3.57,.40),(1.04,50,2.33,.25),(1.88,57,1.75,.24)],
           [(.10,69,2.41,.79),(2.65,66,.78,.53),(3.43,64,.52,.45)]),
    (3.26, [(0,40,3.72,.33),(.96,47,2.33,.23),(1.88,50,1.64,.24)],
           [(.08,67,1.35,.72),(1.61,66,.62,.46),(2.29,64,1.52,.57)]),
    (3.57, [(0,45,3.78,.37),(1.05,52,2.42,.25)],
           [(.13,62,1.76,.60),(2.24,61,1.35,.46)]),
    (4.06, [(0,50,3.48,.34),(.12,57,2.83,.20)],[(.21,62,3.01,.63)]),

    # Return with the same rhythm over a new bass.
    (3.11, [(0,43,3.34,.38),(1.06,50,1.74,.23)],
           [(.08,59,1.02,.57),(1.56,62,.35,.48),(2.08,67,1.16,.64)]),
    (3.20, [(0,45,3.10,.36),(1.03,52,1.88,.23)],
           [(.07,64,1.96,.57),(3.48,57,.38,.40)]),
    (3.02, [(0,47,3.13,.38),(1.03,54,1.64,.21)],
           [(.05,62,1.04,.65),(1.54,66,.36,.54),(2.06,69,1.23,.64)]),
    (3.07, [(0,42,3.27,.37),(.98,49,1.95,.22)],
           [(.04,66,1.50,.59),(2.08,62,1.36,.52)]),

    (3.09, [(0,43,3.23,.40),(.99,50,1.87,.23)],
           [(.10,67,1.01,.61),(1.54,69,.34,.50),(2.05,71,1.35,.65)]),
    (3.08, [(0,45,3.18,.37),(.94,52,2.05,.22)],
           [(.09,69,1.82,.60),(2.53,64,1.10,.48)]),
    (3.21, [(0,50,3.30,.37),(1.19,57,2.16,.20)],
           [(.16,66,1.10,.64),(1.67,64,.38,.43),(2.19,62,1.35,.56)]),
    (3.72, [(.04,45,2.86,.27),(.94,52,2.03,.19)],[(.16,61,2.30,.45)]),

    # One high crest, without adding another instrument.
    (3.19, [(0,47,3.59,.47),(.79,54,2.69,.29),(1.92,62,1.74,.31)],
           [(.08,66,1.28,.68),(1.43,69,.60,.56),(2.06,71,1.42,.75),(3.50,73,.47,.56)]),
    (3.48, [(0,43,3.82,.45),(.97,50,2.69,.33),(1.98,59,1.84,.29)],
           [(.13,74,2.31,.81),(2.56,73,.57,.46),(3.12,71,.81,.56)]),
    (3.15, [(0,42,3.61,.41),(.87,50,2.66,.27),(1.79,57,1.89,.26)],
           [(.08,69,1.59,.71),(1.82,66,.74,.47),(2.61,62,1.20,.59)]),
    (3.45, [(0,40,3.77,.35),(1.10,47,2.09,.25)],
           [(.06,64,1.39,.61),(1.59,67,.58,.49),(2.18,66,1.58,.60)]),
    (3.32, [(0,43,3.60,.36),(.83,50,2.77,.23)],
           [(.12,59,1.50,.52),(1.78,62,.49,.48),(2.29,69,1.37,.63)]),
    (3.54, [(0,45,3.69,.38),(.99,52,2.49,.25)],
           [(.09,67,1.39,.58),(1.50,66,.59,.50),(2.17,64,1.43,.53)]),
    (3.73, [(.01,50,3.59,.34),(1.21,57,1.73,.24)],
           [(.09,62,2.74,.59)]),
    (4.19, [(0,43,3.36,.24),(.23,50,3.24,.18)],[(.41,59,2.73,.38)]),

    # The hearth: one last question, now in the left hand's register.
    (3.51, [(0,38,3.46,.33)],[(.36,54,1.41,.48),(1.83,57,.59,.39),(2.34,59,1.52,.54)]),
    (3.42, [(.09,43,3.37,.28)],[(.28,57,1.94,.45),(2.65,55,1.17,.43)]),
    (3.91, [(.01,45,3.73,.30),(.98,52,2.28,.22)],[(.19,62,1.44,.45),(2.25,61,1.41,.37)]),
    (3.57, [(0,38,3.55,.26)],[(.16,50,.99,.47),(1.61,54,.36,.40),(2.12,57,1.38,.48)]),
    (3.78, [(0,43,3.20,.23),(1.32,50,1.63,.15)],[(.14,59,1.66,.41),(2.22,57,1.23,.33)]),
    (4.55, [(0,38,3.55,.26),(.15,57,3.04,.17)],[(.25,62,3.15,.51)]),
]
# fmt: on


def title(bank):
    piano = Take(bank, sum(duration for duration, _, _ in TITLE))
    start = 0
    for duration, left, right in TITLE:
        beat = duration / 4
        for at, key, length, touch in left + right:
            piano.play(start + beat * at, key, beat * length, touch)
        start += duration
    return room(piano.audio, 0.24, 2.65)


# fmt: off
# The mail runner. Eight bars in 6/8 per line. The four left-hand notes
# each carry two bars. The upper voice plays in eighths, not seconds.
PINE = [
    (10.52, [50,43,40,45], [
        (0,62,1.3),(2,66,.8),(3,69,2.3),(6,66,1.7),(12,67,2.1),(15,66,1.1),(17,64,.8),(18,62,3.5),
        (24,59,1.3),(26,62,.8),(27,67,2.3),(30,64,1.7),(36,64,4.8),(45,57,1.5)]),
    (10.65, [50,43,45,50], [
        (0,62,1.3),(2,66,.8),(3,69,2.3),(6,66,1.7),(12,71,2.2),(15,69,1.5),(18,67,3.6),
        (24,64,2.2),(27,66,1.2),(29,64,.9),(30,61,3.1),(36,62,6.2)]),
    (11.62, [43,50,40,45], [
        (3,59,2.4),(6,62,3.4),(12,57,4.6),(21,54,2.1),(24,55,4.7),(30,59,2.6),
        (36,57,4.1),(45,61,1.7)]),
    (10.76, [47,43,50,45], [
        (0,62,3.7),(6,66,1.7),(8,62,1.2),(12,67,2.7),(15,62,4.6),
        (24,57,2.2),(27,62,1.6),(30,66,3.1),(36,64,5.8)]),
    (10.52, [43,50,40,45], [
        (0,67,2.2),(3,69,1.4),(6,71,3.5),(12,69,3.6),(18,66,1.8),(21,62,1.5),
        (24,64,4),(30,59,2.2),(33,64,1.7),(36,61,4.8),(42,57,3)]),
    (11.74, [50,47,43,45], [
        (0,62,5.2),(9,57,2.2),(12,59,4.2),(18,54,2),(24,55,4),
        (27,59,2.3),(30,62,4.9),(38,64,3.8)]),
    (10.52, [42,43,47,45], [
        (0,62,1.3),(2,66,.8),(3,69,2.3),(6,66,1.7),(12,67,2.1),(15,66,1.1),(17,64,.8),
        (18,62,3.6),(24,71,4.4),(30,69,3.4),(36,64,3.1),(42,61,2)]),
    (10.81, [50,43,45,50], [
        (0,62,2.2),(3,66,1.4),(6,69,3.5),(12,71,4.4),(18,67,3.6),
        (24,64,2.6),(27,66,1.1),(29,64,1),(30,61,3.3),(36,62,7)]),
    (11.98, [43,50,40,45], [
        (3,59,2.1),(6,62,3.2),(12,57,4.8),(21,54,2.5),(24,55,5),
        (30,59,3.2),(36,57,6)]),
]

# The two bowls: a familiar contour, now settling down instead of climbing.
HOME = [
    (12.8,50, [(1.98,66,1.61),(3.58,69,.92),(4.49,71,2.27),(7.16,69,2.92)]),
    (13.4,43, [(2.18,66,1.50),(3.75,64,1.08),(4.89,62,2.78),(7.95,59,2.49)]),
    (12.6,42, [(2.27,62,2.42),(5.0,57,1.7),(6.95,54,2.39)]),
    (14.9,45, [(1.86,57,1.87),(3.88,62,1.9),(6.15,61,1.91),(8.06,57,2.83)]),
    (12.5,47, [(1.35,59,1.57),(3.08,62,1.09),(4.28,66,2.47),(6.98,64,1.72)]),
    (13.3,43, [(1.39,62,2.46),(4.14,59,1.87),(6.86,55,2.83)]),
    (11.8,45, [(1.57,57,1.81),(3.66,64,1.92),(6.43,61,2.36)]),
    (15.3,50, [(1.7,62,2.41),(4.49,57,1.94),(7.66,50,3.7)]),
]
# fmt: on

TRAILS = {
    "snow_entrance": (PINE, 12, (PIANO, HARP, FOLK), 0.24, 2.13, -26.5),
    **PASSES,
    "hearth": (HOME, 0, (PIANO,), 0.22, 2.30, -24.1),
}


def post_run(take, phrases, side):
    # Only the rising answer trades instruments. Let the ski and bell
    # transients through between phrases instead of adding percussion.
    start = 0
    for phrase, (duration, bass, line) in enumerate(phrases):
        beat = duration / 48
        voice = HARP if phrase in (2, 5, 8) else PIANO
        answer = PIANO if voice == HARP else HARP
        for i, root in enumerate(bass):
            at = start + i * 12 * beat
            take.resonance(at - 0.25, root, 12 * beat + 0.42, 0.068)
            take.play(at + 0.018, root, 3.8 * beat, 0.18, PIANO)
            # Let the harp answer in the gap after the melody lands.
            if all(tick != 12 * i + 9 for tick, _, _ in line) and (i != 3 or voice == PIANO):
                fifth = 57 if root == 42 else root + 7
                take.play(at + 9 * beat, fifth, 1.55 * beat, 0.143, answer)
        if side:
            voice = PIANO if phrase in (2, 5, 8) else FOLK
            line = LETTER[phrase]
            # A plucked, open-string skip under the answer, not a snare.
            if voice == FOLK:
                for bar in (0, 2):
                    root = bass[bar]
                    for pulse, pitch in [(3, root + 7), (9, root + 12)]:
                        take.play(start + (bar * 12 + pulse) * beat, pitch, beat * 1.3, 0.15, FOLK)
        for tick, pitch, hold in line:
            stress = (0.54, 0.32, 0.36, 0.425, 0.31, 0.30)[tick % 6]
            if pitch >= 67 or voice == HARP:
                stress *= 0.84
            take.play(start + tick * beat, pitch, hold * beat, stress, voice)
        start += duration


def trail(bank, name):
    side = name.endswith("_side")
    region = name.removesuffix("_side")
    phrases, meter, voices, send, length, target = TRAILS[region]
    take = Take(bank, sum(row[0] for row in phrases), soft=True)
    if region == "snow_entrance":
        post_run(take, phrases, side)
    elif region == "hearth":
        start = 0
        for duration, root, line in phrases:
            take.resonance(start - 1.6, root, duration + 3.3, 0.14)
            for j, (when, pitch, hold) in enumerate(line):
                touch = (1, 0.78, 0.90, 0.72, 0.64)[j]
                take.play(start + when, pitch, hold, touch * 0.61, PIANO)
            start += duration
    else:
        crossing(take, phrases, meter, voices, side)
    return room(take.audio, send, length), target


if __name__ == "__main__":
    cues = ["main_menu", *TRAILS, *(name + "_side" for name in TRAILS if name != "hearth")]
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("library", type=Path, nargs="?")
    args.add_argument("--sources", action="store_true")
    args.add_argument("--only", nargs="+", choices=cues)
    args.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1] / "assets/sounds/music")
    options = args.parse_args()
    songs = options.only or cues
    if options.sources:
        need = {PIANO}
        for name in songs:
            if name != "main_menu":
                need.update(TRAILS[name.removesuffix("_side")][2])
        for instrument in sorted(need):
            for root in SOURCES[instrument][1]:
                print(source_file(instrument, root))
        raise SystemExit
    if options.library is None:
        args.error("Supply the VCSL folder. --sources lists the required keys.")
    options.out.mkdir(parents=True, exist_ok=True)
    for name in songs:
        mix, target = (title(options.library), -21.5) if name == "main_menu" else trail(options.library, name)
        print(name, f"{len(mix) / RATE:.2f}s")
        master(mix, target, options.out / (name + ".ogg"))
