#!/usr/bin/env python3
from pathlib import Path
import wave

import numpy as np


SAMPLE_RATE = 44_100
ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets" / "audio"
RNG = np.random.default_rng(0x51C1)


def envelope(length: int, attack: float = 0.02, release: float = 0.15) -> np.ndarray:
    result = np.ones(length, dtype=np.float64)
    attack_samples = min(length, max(1, round(SAMPLE_RATE * attack)))
    release_samples = min(length, max(1, round(SAMPLE_RATE * release)))
    result[:attack_samples] = np.linspace(0.0, 1.0, attack_samples, endpoint=False)
    result[-release_samples:] *= np.linspace(1.0, 0.0, release_samples)
    return result


def smooth_noise(length: int, radius: int) -> np.ndarray:
    noise = RNG.uniform(-1.0, 1.0, length + radius * 2)
    kernel = np.ones(radius * 2 + 1) / float(radius * 2 + 1)
    return np.convolve(noise, kernel, mode="valid")[:length]


def write_wav(name: str, samples: np.ndarray, peak_level: float = 0.86) -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    samples = np.nan_to_num(samples.astype(np.float64))
    peak = max(float(np.max(np.abs(samples))), 1e-6)
    samples = np.clip(samples / peak * peak_level, -1.0, 1.0)
    pcm = (samples * 32767.0).astype("<i2")
    with wave.open(str(OUTPUT / name), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(SAMPLE_RATE)
        output.writeframes(pcm.tobytes())


def ski_friction() -> np.ndarray:
    duration = 2.0
    length = round(SAMPLE_RATE * duration)
    # Circular smoothing keeps the snow continuous at the loop seam and
    # leaves room for the pitch rise at downhill speed.
    hiss = smooth_noise(length, 4) * 0.58 + smooth_noise(length, 24) * 0.42
    kernel = np.hanning(37)
    soft = np.convolve(np.pad(hiss, 18, mode="wrap"), kernel / kernel.sum(), mode="valid")
    hiss = soft * 0.92 + hiss * 0.08
    # Vary the snow pressure without a pitched drone that bends on braking.
    pressure = np.random.default_rng(312).uniform(0.79, 1.0, 16)
    return hiss * np.interp(np.arange(length), np.arange(16) * length / 16, pressure, period=length)


def brake_snow() -> np.ndarray:
    length = round(SAMPLE_RATE * 0.32)
    time = np.arange(length) / SAMPLE_RATE
    rng = np.random.default_rng(0xED63)
    snow = rng.standard_normal(length)

    def smooth(width):
        window = np.hanning(width)
        return np.convolve(snow, window / window.sum(), mode="same")

    # The edge brushes loose snow first. Only the muffled compression remains
    # as the skis settle, with no separate impact or periodic crunches.
    body = smooth(91)
    powder = body - smooth(321)
    grain = (smooth(33) - body) * np.exp(-time * 12.0)
    rise = np.sin(np.minimum(time / 0.041, 1.0) * np.pi / 2) ** 2
    return (powder + 0.76 * grain) * rise * np.exp(-time * 8.0) * envelope(length, 0.01, 0.12)


def landing_snow() -> np.ndarray:
    duration = 0.48
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    thump = np.sin(2.0 * np.pi * (82.0 - 34.0 * time) * time) * np.exp(-time * 10.0)
    powder = smooth_noise(length, 9) * np.exp(-time * 7.0)
    return (0.72 * thump + 0.45 * powder) * envelope(length, 0.004, 0.18)


def mountain_wind() -> np.ndarray:
    duration = 4.0
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    body = smooth_noise(length, 120) * 0.72 + smooth_noise(length, 760) * 1.2
    howl = 0.16 * np.sin(2.0 * np.pi * 92.0 * time + 0.8 * np.sin(2.0 * np.pi * 0.25 * time))
    breath = 0.68 + 0.24 * np.sin(2.0 * np.pi * 0.5 * time) ** 2
    return (body * breath + howl) * 0.72


def ice_crack() -> np.ndarray:
    duration = 0.92
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    result = np.zeros(length)
    for offset, strength in [(0.02, 1.0), (0.09, 0.72), (0.17, 0.54), (0.31, 0.38)]:
        index = round(offset * SAMPLE_RATE)
        width = round((0.018 + offset * 0.02) * SAMPLE_RATE)
        end = min(length, index + width)
        # Round each fracture separately; a fade at the start of the file
        # does not catch the loud second and third cracks.
        grain = smooth_noise(end - index, 1)
        kernel = np.hanning(23)
        grain = np.convolve(grain, kernel / kernel.sum(), mode="same")
        result[index:end] += strength * grain * envelope(len(grain), 0.003, 0.016)
    for frequency, strength in [(192.0, 0.16), (380.0, 0.22), (710.0, 0.12), (1230.0, 0.042)]:
        result += np.sin(2.0 * np.pi * frequency * time) * np.exp(-time * (5.8 + frequency / 500.0)) * strength
    return result * envelope(length, 0.008, 0.22)


def build_combat() -> None:
    # Keep the action palette independent from the environment's random sequence.
    rng = np.random.default_rng(0xC01D)
    # duration, leading edge, air bandwidth, low impact, individual ice crystals
    for name, duration, onset, cutoff, impact, grains in [
        ("enemy_swish", 0.30, 0.065, 980, 0.08, 4),
        ("enemy_rush", 0.43, 0.035, 670, 0.25, 27),
        ("enemy_heavy", 0.46, 0.046, 430, 0.86, 12),
        ("enemy_frost", 0.35, 0.023, 1240, 0.21, 21),
        ("player_hurt", 0.29, 0.006, 505, 1.04, 9),
        ("boss_telegraph", 0.67, 0.12, 290, 0.65, 34),
        ("ice_strike", 0.47, 0.019, 490, 0.64, 12),
    ]:
        n = round(duration * SAMPLE_RATE)
        t = np.arange(n) / SAMPLE_RATE
        freq = np.fft.rfftfreq(n, 1 / SAMPLE_RATE)
        spectrum = np.fft.rfft(rng.normal(size=n))
        band = freq / cutoff
        air = np.fft.irfft(spectrum * band / (1 + band**2)**1.7, n)
        dt = np.maximum(t - onset, 0)
        swell = np.minimum(t / onset, 1)**1.6 * np.exp(-dt * 4 / duration)
        sound = air / air.std() * swell * 0.20
        for hz in (78, 113, 182, 307):
            sound += impact * np.sin(2 * np.pi * hz * dt) * np.exp(-dt * 9 / duration) * (80 / hz)
        for delay in rng.uniform(onset * 0.6, duration * 0.62, grains):
            u = np.maximum(t - delay, 0)
            if name == "ice_strike":
                hz = rng.uniform(240, 1120)
            elif name == "enemy_frost":
                hz = rng.uniform(510, 1690)
            else:
                hz = rng.uniform(460, 2200)
            grain = np.sin(2 * np.pi * hz * u) * np.exp(-u * rng.uniform(35, 140))
            sound += grain * (0.13 if name == "enemy_frost" else 0.23) * np.exp(-delay * 3 / duration)
        if name == "ice_strike":
            # Two brief flexes in the same ice sheet as the hammer lands.
            for delay, hz in [(0.039, 294), (0.083, 441)]:
                u = np.maximum(t - delay, 0)
                sound += 0.15 * np.sin(2 * np.pi * hz * u) * np.exp(-37 * u)
        if name in ("enemy_swish", "enemy_frost", "enemy_rush", "ice_strike"):
            # Keep the wind-up audible without the bright hiss of repeated casts.
            kernel = np.hanning(21 if name == "ice_strike" else 39)
            soft = np.convolve(sound, kernel / kernel.sum(), mode="same")
            sound = soft if name == "ice_strike" else 0.85 * soft + 0.15 * sound
        write_wav(name + ".wav", sound * envelope(n, 0.003, duration * 0.3))


def build_blade() -> None:
    # Short, dry contacts. The blade's air peaks just as the first cut is active.
    rng = np.random.default_rng(0xED6E)
    t = np.arange(round(SAMPLE_RATE * 0.265)) / SAMPLE_RATE

    def brush(width: int) -> np.ndarray:
        kernel = np.hanning(width)
        air = np.convolve(rng.standard_normal(t.size), kernel, mode="same")
        return air / air.std()

    def ring(hz: float, decay: float, delay: float = 0.0) -> np.ndarray:
        age = np.maximum(t - delay, 0.0)
        return np.sin(2 * np.pi * hz * age) * np.exp(-age * decay)

    def emit(name: str, sound: np.ndarray) -> None:
        write_wav("blade_" + name + ".wav", sound * envelope(len(t), 0.001, 0.066))

    air = brush(52) * np.exp(-((t - 0.060) / 0.044)**2)
    edge = brush(32) * np.exp(-((t - 0.078) / 0.021)**2)
    emit("draw", air + 0.42 * edge + 0.19 * brush(115) * np.exp(-10 * t))
    emit("cast", 0.42 * edge + 0.85 * air + 0.18 * ring(655, 24, 0.052) + 0.09 * ring(983, 29, 0.069))
    cut = 0.72 * brush(22) * np.exp(-106 * t) + 0.36 * brush(72) * np.exp(-33 * t)
    bite = cut + 0.87 * ring(142, 44) + 0.55 * ring(236, 53) + 0.26 * ring(351, 65)
    emit("bite", bite + 0.10 * air + 0.12 * ring(761, 41))
    # Stopped by metal: light, inharmonic and short. No deep body underneath.
    bind = cut + 0.48 * ring(492, 33) + 0.38 * ring(831, 23) + 0.19 * ring(1359, 36, 0.007)
    emit("bind", bind + 0.14 * ring(839, 32) + 0.20 * ring(283, 51))
    emit("answer", bite + 0.48 * ring(96, 27) + 0.25 * ring(587, 19, 0.015)
         + 0.15 * ring(880, 23, 0.028) + 0.17 * edge)
    chips = sum(0.21 * ring(rng.uniform(525, 1790), rng.uniform(48, 107), delay)
                for delay in rng.uniform(0.007, 0.112, 11))
    emit("split", bite + 0.95 * ring(90, 21) + 0.36 * ring(178, 35, 0.019) + chips)
    emit("fall", brush(103) * np.exp(-19 * t) + 0.63 * ring(73, 17) + chips * 0.46)


def listening_bell() -> np.ndarray:
    # Two close, damped forks beat against each other below the pickup chime.
    time = np.arange(round(SAMPLE_RATE * 0.78)) / SAMPLE_RATE
    tone = np.zeros_like(time)
    for hz, strength, decay in [(216, 0.34, 6), (324, 0.52, 4), (329, 0.45, 4.6),
                                (650, 0.18, 8), (883, 0.06, 15)]:
        tone += strength * np.sin(2 * np.pi * hz * time) * np.exp(-decay * time)
    return tone * envelope(len(time), 0.018, 0.22)


def wind_pipe() -> np.ndarray:
    # A stopped wooden pipe. Keep the breath local to this instrument so that
    # rebuilding it separately cannot change the seed of any other cue.
    t = np.arange(round(SAMPLE_RATE * 1.32)) / SAMPLE_RATE
    rng = np.random.default_rng(2517)
    air = np.convolve(rng.normal(size=len(t)), np.hanning(63) / 31.0, mode="same")
    phase = 2 * np.pi * 196.0 * t + 0.11 * np.sin(2 * np.pi * 3.4 * t)
    phase += 0.53 * np.exp(-48.0 * t)
    tone = np.sin(phase) + 0.09 * np.sin(2 * phase) + 0.19 * np.sin(3 * phase)
    tone += 0.04 * np.sin(5 * phase) * np.exp(-8.0 * t)
    breath = 0.22 * air * np.exp(-7.0 * t) + 0.018 * air
    voice = (tone + breath) * np.exp(-2.25 * t) * envelope(len(t), 0.052, 0.92)
    echo = voice.copy()
    for delay, volume in ((0.127, 0.21), (0.237, 0.11), (0.38, 0.07)):
        offset = round(delay * SAMPLE_RATE)
        echo[offset:] += voice[:-offset] * volume
    return echo * envelope(len(t), 0.01, 0.28)


def narrative_chime() -> np.ndarray:
    duration = 2.2
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    result = np.zeros(length)
    for frequency, strength, decay in [
        (261.625, 0.37, 2.8),
        (523.25, 0.52, 2.6),
        (783.99, 0.21, 3.7),
        (1046.5, 0.062, 5.0),
    ]:
        result += strength * np.sin(2.0 * np.pi * frequency * time) * np.exp(-time * decay)
    return result * envelope(length, 0.028, 0.39)


def cave_ambience() -> np.ndarray:
    duration = 4.0
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    hum = 0.30 * np.sin(2.0 * np.pi * 54.0 * time) + 0.18 * np.sin(2.0 * np.pi * 81.0 * time)
    air = smooth_noise(length, 560) * 0.72
    shimmer = 0.08 * np.sin(2.0 * np.pi * 312.0 * time + 0.7 * np.sin(2.0 * np.pi * 0.5 * time))
    return hum + air + shimmer


def foundry_drive() -> np.ndarray:
    # Circular filtered noise and whole cycles keep the bearing seamless.
    rng = np.random.default_rng(4931)
    time = np.arange(6 * SAMPLE_RATE) / SAMPLE_RATE
    noise = rng.normal(size=len(time))
    freq = np.fft.rfftfreq(len(time), 1 / SAMPLE_RATE)
    grit = np.fft.irfft(np.fft.rfft(noise) * (freq / 180) / (1 + (freq / 240)**4))
    phase = 2 * np.pi * time
    bearing = 0.09 * np.sin(phase * 82 + 0.35 * np.sin(phase / 3))
    bearing += 0.035 * np.sin(phase * 123)
    return (grit + bearing) * (0.78 + 0.12 * np.cos(phase * 1.5) + 0.1 * np.sin(phase / 6))


def foundry_ratchet() -> np.ndarray:
    time = np.arange(round(0.67 * SAMPLE_RATE)) / SAMPLE_RATE
    result = np.zeros_like(time)
    for start, level in [(0, 0.6), (0.155, 0.82), (0.275, 1.0)]:
        t = np.maximum(0, time - start)
        click = sum(np.sin(2 * np.pi * hz * t) * gain
                    for hz, gain in [(147, 1), (356, 0.48), (604, 0.17), (913, 0.08)])
        result += level * click * (1 - np.exp(-t * 640)) * np.exp(-t * 21)
    return result * envelope(len(time), 0.005, 0.1)


def main() -> None:
    write_wav("ski_friction_loop.wav", ski_friction(), peak_level=0.58)
    write_wav("brake_snow.wav", brake_snow(), peak_level=0.26)
    # Reserve the old scrape, low layer and five bursts so the landing,
    # wind and crack still start at their original offsets in the noise bank.
    RNG.bit_generator.advance(27348 + 27412 + 5 * 1102)
    write_wav("landing_snow.wav", landing_snow())
    write_wav("mountain_wind_loop.wav", mountain_wind())
    write_wav("ice_crack.wav", ice_crack())
    build_combat()
    build_blade()
    write_wav("listening_bell.wav", listening_bell())
    write_wav("wind_pipe.wav", wind_pipe())
    write_wav("narrative_chime.wav", narrative_chime())
    write_wav("cave_ambience_loop.wav", cave_ambience())
    write_wav("foundry_drive.wav", foundry_drive())
    write_wav("foundry_ratchet.wav", foundry_ratchet())


if __name__ == "__main__":
    main()
