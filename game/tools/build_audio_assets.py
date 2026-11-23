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


def write_wav(name: str, samples: np.ndarray) -> None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    samples = np.nan_to_num(samples.astype(np.float64))
    peak = max(float(np.max(np.abs(samples))), 1e-6)
    samples = np.clip(samples / peak * 0.86, -1.0, 1.0)
    pcm = (samples * 32767.0).astype("<i2")
    with wave.open(str(OUTPUT / name), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(SAMPLE_RATE)
        output.writeframes(pcm.tobytes())


def ski_friction() -> np.ndarray:
    duration = 2.0
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    hiss = smooth_noise(length, 4) * 0.58 + smooth_noise(length, 24) * 0.42
    grooves = 0.12 * np.sin(2.0 * np.pi * 23.0 * time) + 0.07 * np.sin(2.0 * np.pi * 41.0 * time)
    pulse = 0.72 + 0.18 * np.sin(2.0 * np.pi * 2.0 * time) ** 2
    return (hiss * pulse + grooves) * 0.72


def brake_snow() -> np.ndarray:
    duration = 0.62
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    scrape = smooth_noise(length, 3) * np.exp(-time * 3.2)
    low = smooth_noise(length, 35) * np.exp(-time * 4.0)
    crunch = np.zeros(length)
    for offset in [0.06, 0.12, 0.19, 0.28, 0.36]:
        index = round(offset * SAMPLE_RATE)
        width = round(0.025 * SAMPLE_RATE)
        end = min(length, index + width)
        crunch[index:end] += RNG.uniform(-1.0, 1.0, end - index) * np.linspace(1.0, 0.0, end - index)
    return (0.65 * scrape + 0.30 * low + 0.38 * crunch) * envelope(length, 0.008, 0.20)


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
        result[index:end] += smooth_noise(end - index, 1) * np.linspace(strength, 0.0, end - index)
    for frequency, strength in [(380.0, 0.26), (710.0, 0.19), (1230.0, 0.11)]:
        result += np.sin(2.0 * np.pi * frequency * time) * np.exp(-time * (5.8 + frequency / 500.0)) * strength
    return result * envelope(length, 0.002, 0.22)


def boss_telegraph() -> np.ndarray:
    duration = 0.72
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    phase = 2.0 * np.pi * (155.0 * time + 190.0 * time * time)
    pulse = np.sin(phase) * (0.42 + 0.58 * np.sin(np.pi * np.clip(time / duration, 0.0, 1.0)) ** 2)
    overtone = 0.26 * np.sin(phase * 2.01) + 0.12 * np.sin(phase * 3.02)
    return (pulse + overtone) * envelope(length, 0.025, 0.22)


def narrative_chime() -> np.ndarray:
    duration = 2.2
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    result = np.zeros(length)
    for frequency, strength, decay in [
        (523.25, 0.60, 2.2),
        (783.99, 0.34, 2.8),
        (1046.5, 0.22, 3.4),
        (1567.98, 0.10, 4.0),
    ]:
        result += strength * np.sin(2.0 * np.pi * frequency * time) * np.exp(-time * decay)
    return result * envelope(length, 0.006, 0.34)


def cave_ambience() -> np.ndarray:
    duration = 4.0
    length = round(SAMPLE_RATE * duration)
    time = np.arange(length) / SAMPLE_RATE
    hum = 0.30 * np.sin(2.0 * np.pi * 54.0 * time) + 0.18 * np.sin(2.0 * np.pi * 81.0 * time)
    air = smooth_noise(length, 560) * 0.72
    shimmer = 0.08 * np.sin(2.0 * np.pi * 312.0 * time + 0.7 * np.sin(2.0 * np.pi * 0.5 * time))
    return hum + air + shimmer


def main() -> None:
    write_wav("ski_friction_loop.wav", ski_friction())
    write_wav("brake_snow.wav", brake_snow())
    write_wav("landing_snow.wav", landing_snow())
    write_wav("mountain_wind_loop.wav", mountain_wind())
    write_wav("ice_crack.wav", ice_crack())
    write_wav("boss_telegraph.wav", boss_telegraph())
    write_wav("narrative_chime.wav", narrative_chime())
    write_wav("cave_ambience_loop.wav", cave_ambience())


if __name__ == "__main__":
    main()
