"""Recordings and acoustic space shared by the title and the trails.

Unmodified source keys: Versilian Community Sample Library (CC0), not
shipped with the game. The folk harp, reed and bar labels run one octave low in
this set; the keys here are sounding pitches, not filename pitches.
"""

from fractions import Fraction
from functools import lru_cache
from pathlib import Path

import numpy as np
import pyloudnorm
import soundfile as sf
from scipy import signal

RATE = 44100
PIANO = "Chordophones/Zithers/Grand Piano, Steinway B/NoSus"
HARP = "Chordophones/Composite Chordophones/Concert Harp"
FOLK = "Chordophones/Composite Chordophones/Folk Harp"
VIBES = "Idiophones/Struck Idiophones/Vibraphone/Soft Mallets"
WIND = "Aerophones/Edge-blown Aerophones/Baroque Bass Recorder/Sustain"
WOOD = "Idiophones/Struck Idiophones/Marimba"
SOURCES = {
    PIANO: ("JHPiano_NoSus_Close_{}_vl2_rr1.wav", range(36, 77, 2)),
    HARP: ("KSHarp_{}_mf1.wav", (45, 52, 55, 59, 62, 65, 69)),
    FOLK: ("EWHarp_Normal_{}_v2_RR1.wav", range(48, 73, 2)),
    VIBES: ("Vibes_soft_{}_v1_rr1_Main.wav", (53, 57, 67, 71)),
    WIND: ("BassRecorder_Sus_{}_rr1_Main.wav", (60, 62, 64, 66, 68, 70)),
    WOOD: ("Marimba_hit_Outrigger_{}_soft_01.wav", (41, 48, 55, 59, 65)),
}
NAMES = ("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B")


def source_file(instrument, root):
    octave = root // 12 - (2 if instrument in (FOLK, WIND, WOOD, VIBES) else 1)
    key = NAMES[root % 12] + str(octave)
    return Path(instrument) / SOURCES[instrument][0].format(key)


def filtered(audio, hz, kind="lowpass"):
    return signal.sosfilt(signal.butter(2, hz, btype=kind, output="sos", fs=RATE), audio, axis=0)


def room(dry, amount, decay):
    """A few timber reflections, then a diffuse, dark tail. Wrap it into the first bar."""
    rng = np.random.default_rng(733)
    t = np.arange(round(decay * RATE)) / RATE
    wet = np.empty_like(dry)
    for ch in range(2):
        noise = rng.standard_normal(len(t)) * np.exp(-7.1 * t / decay)
        noise *= np.clip((t - 0.043) / 0.056, 0, 1)
        ir = filtered(filtered(noise, 185, "highpass"), 2440)
        ir /= np.linalg.norm(ir)
        for dt, strength in [(0.023, 0.40), (0.034, -0.22), (0.058, 0.16)]:
            ir[round((dt + 0.003 * ch) * RATE)] += strength
        echo = signal.oaconvolve(dry[:, 1 - ch], ir)
        wet[:, ch] = echo[: len(dry)]
        wet[: len(ir) - 1, ch] += echo[len(dry) :]
    return dry + wet * (amount * dry.std() / max(wet.std(), 1e-9))


@lru_cache(maxsize=32)
def recorded(bank, instrument, midi, soft):
    # Prefer transposing a nearby recording down. No octave jumps between keys.
    root = min(SOURCES[instrument][1], key=lambda k: (abs(midi - k), -k))
    source = source_file(instrument, root)
    file = bank / source
    if not file.exists():
        file = bank / source.name
    clip, rate = sf.read(file, frames=RATE * 7, always_2d=True)
    ratio = Fraction((RATE / rate) * 2 ** ((root - midi) / 12)).limit_denominator(480)
    if ratio != 1:
        clip = signal.resample_poly(clip, ratio.numerator, ratio.denominator, axis=0)
    voice = {
        PIANO: (1480 if soft else 2850, 0.031 if soft else 0.012),
        WIND: (1120, 0.245),
        HARP: (1540, 0.038),
        FOLK: (2370, 0.022),
        VIBES: (1370, 0.040),
        WOOD: (1050, 0.018),
    }
    tone, rise = voice[instrument]
    clip = filtered(filtered(clip, 40, "highpass"), tone)
    # Keep the centre stable on mono speakers even on widely spaced microphones.
    mid = clip.mean(axis=1)
    side = (clip[:, 0] - clip[:, 1]) * 0.5
    side *= min(0.62, 0.58 * mid.std() / max(side.std(), 1e-8))
    x = np.column_stack((mid + side, mid - side))
    attack = round(rise * RATE)
    x[:attack] *= np.sin(np.linspace(0, np.pi / 2, attack)[:, None]) ** 2
    x[-2048:] *= np.linspace(1, 0, 2048)[:, None]
    depth = 0.7 * x[: RATE // 3].std() + 0.3 * x[:RATE].std()
    if soft and instrument in (PIANO, HARP, FOLK):
        # Attenuate only the hammer/pluck, not the resonant part of the note.
        end = round(0.31 * RATE)
        peak = np.max(np.abs(x[:end]))
        gain = min(1.0, 2.65 * depth / max(peak, 1e-6))
        x[:end] *= 1 - (1 - gain) * np.cos(np.linspace(0, np.pi / 2, end)[:, None]) ** 2
    return (x / max(depth, 1e-6)).astype(np.float32)


class Take:
    def __init__(self, samples, seconds, *, soft=False):
        self.samples = samples
        self.soft = soft
        self.audio = np.zeros((round(seconds * RATE), 2), dtype=np.float32)

    def place(self, at, segment):
        start = round(at * RATE) % len(self.audio)
        n = min(len(segment), len(self.audio) - start)
        self.audio[start : start + n] += segment[:n]
        if n < len(segment):
            self.audio[: len(segment) - n] += segment[n:]

    def play(self, at, midi, hold, touch, instrument=PIANO):
        key = recorded(self.samples, instrument, midi, self.soft)
        release = 0.95 if self.soft else 0.54
        n = min(len(key), round((hold + release) * RATE))
        t = np.maximum(0.0, (np.arange(n) / RATE - hold) / release)
        self.place(at, key[:n] * (touch * np.exp(-8 * t**1.37))[:, None])

    def resonance(self, at, midi, duration, level):
        # One low sympathetic string. Rise after the attack, fall away before
        # the next phrase. No loop of recorded wind under the real wind bus.
        t = np.arange(round(duration * RATE)) / RATE
        phase = (2 * np.pi * 440 * 2 ** ((midi - 69) / 12)) * t
        gain = np.sin(np.pi * t / duration) ** 1.45 * level
        sample = np.empty((len(t), 2), dtype=np.float32)
        for ch, detune in enumerate([0.99996, 1.00004]):
            phi = phase * detune + ch * 0.23
            strain = np.sin(phi) + 0.23 * np.sin(phi * 2.001) + 0.077 * np.sin(phi * 3.003)
            sample[:, ch] = gain * strain
        self.place(at, sample)


def master(audio, target, path):
    meter = pyloudnorm.Meter(RATE)
    level = meter.integrated_loudness(audio)
    gain = 10 ** ((target - level) / 20)
    mix = audio * gain
    # Catch isolated kick peaks in both channels together, never hard clip.
    if np.max(np.abs(mix)) > 0.76:
        from scipy.ndimage import maximum_filter1d, uniform_filter1d

        peak = maximum_filter1d(np.max(np.abs(mix), axis=1), int(0.044 * RATE), mode="wrap")
        trim = np.minimum(1.0, 0.76 / np.maximum(peak, 1e-6))
        mix *= uniform_filter1d(trim, int(0.026 * RATE), mode="wrap")[:, None]
    # Keep individual writes small: a full stereo movement can exceed the Vorbis encoder buffer.
    with sf.SoundFile(path, "w", RATE, 2, subtype="VORBIS", compression_level=0.56) as stream:
        for i in range(0, len(audio), 8192):
            stream.write(mix[i : i + 8192])
