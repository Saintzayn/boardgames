"""Makes every sound effect in assets/sounds from scratch (needs numpy).

Run it again after changing a recipe:  python tool/make_sounds.py
"""
import pathlib
import wave

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).parent.parent / "assets" / "sounds"
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(seconds, low, high):
    """White noise limited to a frequency band."""
    n = int(RATE * seconds)
    spectrum = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spectrum *= 1 / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4)
    x = np.fft.irfft(spectrum, n)
    return x / np.abs(x).max()


def knock(pitch=420, decay=0.045, seconds=0.22, body=1.0, click=0.5):
    """Something solid set down on wood: a few dull modes and a short tap."""
    x = t(seconds)
    out = np.zeros_like(x)
    for ratio, level, d in ((1, 1, 1), (2.42, 0.5, 0.6), (4.1, 0.28, 0.4), (6.7, 0.12, 0.25)):
        out += body * level * np.sin(2 * np.pi * pitch * ratio * x + ratio) * np.exp(-x / (decay * d))
    out += click * noise(seconds, 900, 5200) * np.exp(-x / 0.006)
    return out * np.minimum(x / 0.0008, 1)


def bell(pitch, decay=0.5, seconds=1.0, bright=0.35):
    x = t(seconds)
    out = np.sin(2 * np.pi * pitch * x) * np.exp(-x / decay)
    out += bright * np.sin(2 * np.pi * pitch * 2 * x) * np.exp(-x / (decay * 0.5))
    out += bright * 0.5 * np.sin(2 * np.pi * pitch * 3.01 * x) * np.exp(-x / (decay * 0.28))
    return out * np.minimum(x / 0.003, 1)


def swish(seconds=0.22, low=1500, high=7000, peak=0.35):
    x = t(seconds) / seconds
    return noise(seconds, low, high) * np.where(x < peak, x / peak, (1 - x) / (1 - peak)) ** 1.6


def mix(*parts):
    """parts: (start in seconds, level, samples)"""
    n = max(int(s * RATE) + len(x) for s, _, x in parts)
    out = np.zeros(n)
    for s, level, x in parts:
        i = int(s * RATE)
        out[i : i + len(x)] += level * x
    return out


def save(name, x, peak=0.7):
    x = x / np.abs(x).max() * peak
    fade = min(len(x), int(RATE * 0.012))
    x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype("<i2").tobytes())


def dice():
    """Two dice: a rattle that slows down and settles."""
    parts, at, gap = [], 0.0, 0.035
    while at < 0.62:
        level = 0.55 + 0.45 * rng.random()
        parts.append((at, level * (1 - at * 0.6), knock(900 + 700 * rng.random(), 0.016, 0.1, 0.8, 0.9)))
        at += gap * (0.7 + 0.6 * rng.random())
        gap *= 1.13
    parts += [(0.68, 0.7, knock(760, 0.02, 0.12, 0.8, 0.8)), (0.79, 0.45, knock(840, 0.02, 0.12, 0.8, 0.8))]
    return mix(*parts)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    # Chess
    save("move", knock(330, 0.04))
    save("capture", mix((0, 0.8, knock(520, 0.03, 0.15, 0.9, 1.0)), (0.055, 1, knock(260, 0.055, 0.28))), 0.8)
    save("check", mix((0, 0.9, knock(330)), (0.05, 0.4, bell(740, 0.16, 0.4)), (0.15, 0.4, bell(988, 0.2, 0.5))))
    save("promote", mix((0, 0.8, knock(330)), *[(0.06 + i * 0.08, 0.4, bell(p, 0.22, 0.6)) for i, p in enumerate((523, 659, 784))]))
    # Checkers
    save("slide", mix((0, 0.25, swish(0.1, 700, 3500)), (0.06, 1, knock(610, 0.026, 0.14, 1, 0.6))))
    save("hop", mix((0, 0.7, knock(680, 0.024, 0.12, 1, 0.8)), (0.1, 1, knock(470, 0.036, 0.2, 1, 0.8))), 0.8)
    save("crown", mix((0, 1, knock(560, 0.03)), (0.08, 0.45, bell(880, 0.3, 0.7)), (0.18, 0.45, bell(1319, 0.35, 0.8))))
    # Colony
    save("dice", dice())
    save("road", mix((0, 0.3, swish(0.12, 400, 2200)), (0.07, 1, knock(230, 0.06, 0.26, 1, 0.5)), (0.17, 0.45, knock(260, 0.04, 0.2, 1, 0.4))))
    save("house", mix((0, 0.8, knock(700, 0.03, 0.16, 0.9, 1)), (0.15, 0.9, knock(720, 0.03, 0.16, 0.9, 1)), (0.32, 1, knock(300, 0.07, 0.32))))
    save("city", mix((0, 1, knock(120, 0.12, 0.45, 1, 0.5)), (0.16, 0.7, knock(170, 0.09, 0.35)), (0.24, 0.4, bell(392, 0.45, 1.0)), (0.32, 0.4, bell(587, 0.5, 1.1))), 0.8)
    save("card", mix((0, 1, swish(0.2)), (0.14, 0.5, knock(1100, 0.012, 0.07, 0.4, 1))), 0.45)
    save("trade", mix(*[(d, l, bell(p, 0.09, 0.3, 0.7)) for d, l, p in ((0, 0.7, 2093), (0.07, 0.9, 2637), (0.13, 0.7, 2349))]), 0.4)
    x = t(0.7)
    growl = np.sin(2 * np.pi * (150 * x - 55 * x * x)) + 0.5 * np.sin(2 * np.pi * (226 * x - 80 * x * x))
    save("robber", mix((0, 0.8, growl * np.exp(-x / 0.25) * np.minimum(x / 0.02, 1)), (0, 0.7, knock(95, 0.1, 0.4, 1, 0.4))))
    # Shared
    save("turn", mix((0, 0.8, bell(659, 0.22, 0.5, 0.2)), (0.11, 1, bell(880, 0.3, 0.7, 0.2))), 0.4)
    save("win", mix(*[(i * 0.12, 0.8, bell(p, 0.35, 0.9)) for i, p in enumerate((523, 659, 784))], (0.38, 1, bell(1047, 0.7, 1.5)), (0.38, 0.6, bell(784, 0.7, 1.5))), 0.6)
    save("lose", mix((0, 0.9, bell(392, 0.35, 0.8, 0.2)), (0.2, 0.9, bell(330, 0.4, 0.9, 0.2)), (0.42, 1, bell(262, 0.7, 1.4, 0.2))), 0.5)
    # Hidden words
    save("right", mix((0, 0.5, knock(900, 0.015, 0.08, 0.5, 1)), (0.04, 0.8, bell(784, 0.18, 0.5)), (0.13, 1, bell(1175, 0.3, 0.8))), 0.5)
    save("wrong", mix((0, 0.5, knock(500, 0.02, 0.1, 0.6, 1)), (0.04, 1, knock(155, 0.14, 0.5, 1, 0.2)), (0.17, 0.8, knock(130, 0.16, 0.5, 1, 0.1))), 0.65)
    # Property game
    save("cash", mix(*[(d, l, bell(p, 0.05, 0.16, 0.9)) for d, l, p in ((0, 0.8, 1760), (0.05, 1, 1976), (0.1, 0.6, 1661))], (0.02, 0.4, swish(0.14, 2500, 9000))), 0.4)


main()
