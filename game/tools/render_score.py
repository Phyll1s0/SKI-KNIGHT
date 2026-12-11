"""Render the original Ski Knight score. Requires numpy and soundfile (offline only)."""
import math
from pathlib import Path
import soundfile as sf

import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parents[1] / "assets/sounds/music"
# tempo, metre, tonic, lead colour, relative mix
SCORES = {
    "main_menu": (80, 4, 62, "reed", .65),
    "snow_entrance": (74, 3, 67, "harp", .44),
    "glacier_maze": (72, 4, 64, "glass", .43),
    "blizzard": (68, 3, 62, "reed", .47),
    "ice_cave": (63, 4, 57, "glass", .42),
    "snowy_peak": (77, 3, 69, "reed", .48),
    "keepers": (126, 4, 62, "horn", .76),
}
# Four rising notes, answered by a longer falling phrase.
PHRASES = [(0, 2, 4), (6, 5), (4, 1, 3), (2,), (0, 2, 5), (7, 6), (4, 3, 1), (0,)]


def render(name, bpm, beats, tonic, lead, peak):
    beat = 60 / bpm
    bars = 16
    size = round(bars * beats * beat * RATE)
    mix = np.zeros((size, 2))
    noisy = np.random.default_rng(1729)
    scale = [0, 2, 3 if name in ("ice_cave", "glacier_maze") else 4, 5, 7, 9, 10 if name == "blizzard" else 11]

    def pitch(degree):
        octaves, note = divmod(degree, 7)
        return tonic + 12 * octaves + scale[note]

    def voice(at, dur, degree, kind, gain, pan):
        length = max(3, round(dur * beat * RATE))
        t = np.arange(length) / RATE
        f = 440 * 2 ** ((pitch(degree) - 69) / 12)
        phase = math.tau * f * t
        wave = np.sin(phase)
        if kind == "drum":
            wave = np.sin(math.tau*(49*t+1.7*(1-np.exp(-20*t)))) * np.exp(-9*t)
            wave += noisy.normal(0, .16, length) * np.exp(-38*t)
        elif kind in ("harp", "glass"):
            wave += .42*np.sin(2*phase)*np.exp(-2*t) + .15*np.sin(phase*(4.02 if kind == "glass" else 3))*np.exp(-3*t)
            wave *= np.exp(-t*(2.5 if kind == "harp" else 1.35))
        else:
            wave += (.42 if kind == "horn" else .18)*np.sin(2*phase+.03*np.sin(23*t)) + .13*np.sin(3*phase)
            wave *= .87+.13*np.sin(5*t)
        attack = {"pad": .42, "reed": .13, "horn": .065}.get(kind, .009)
        release = .24 if kind in ("pad", "reed", "glass") else .075
        wave *= np.minimum(1,t/attack) * np.clip((t[-1]-t)/release,0,1) * gain
        start = round(at*beat*RATE) % size
        stereo = wave[:, None]*np.sqrt([1-pan, pan])
        n = min(size-start,length)
        mix[start:start+n] += stereo[:n]
        mix[:length-n] += stereo[n:]

    for bar in range(bars):
        at = bar * beats
        root = [0,-2,-4,-3,-5,-2,-3,-4][bar % 8]
        for i, interval in enumerate((0, 4, 9)):
            voice(at+i*.038, beats+.45, root+interval-7, "pad", .095/(1+i*.43), .26+i*.24)
        phrase = PHRASES[bar % 8]
        for i, degree in enumerate(phrase):
            voice(at+.12+i*beats/len(phrase), beats/len(phrase)*.94, degree+(7 if bar >= 8 and bar%4==2 else 0),
                  lead, .26 if lead=="horn" else .19, .53)
        stride = .5 if name=="keepers" else (1.5 if beats==3 else 1)
        for i in range(round(beats/stride)):
            voice(at+i*stride, stride*1.7, root+[0,4,7,9][(i+bar)%4]-7,
                  "harp", .15 if name=="keepers" else .068, .32+.18*(i%3))
        if name == "keepers":
            for offset, gain in ((0,.38),(1.5,.18),(2,.31),(3.5,.22)):
                voice(at+offset,.68,0,"drum",gain,.48)
        elif bar%4 == 3:
            voice(at+beats*.53,beats*1.3,root+11,"glass",.093,.73)
    # Wrap the room tail into the downbeat so an Ogg loop has no silent seam.
    dry = mix.copy()
    for delay, gain in ((.123,.13),(.263,.085),(.407,.045)):
        mix += np.roll(dry[:, ::-1], round(delay*RATE), axis=0)*gain
    sf.write(OUT/(name+".ogg"), mix*(peak/np.max(np.abs(mix))), RATE, subtype="VORBIS")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for title, settings in SCORES.items():
        render(title, *settings)
