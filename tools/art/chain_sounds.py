"""Chain sounds, built from struck-iron partials. No samples, no AI.
python3 tools/art/chain_sounds.py"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "../../assets/sounds")
rng = np.random.default_rng(7)


def link(seconds, pitch, bright):
    """One iron link struck: uneven partials that die at different speeds."""
    t = np.arange(int(seconds * RATE)) / RATE
    out = np.zeros_like(t)
    for ratio in (1.0, 1.58, 2.31, 3.17, 4.43, 5.9):
        f = pitch * ratio * rng.uniform(0.97, 1.03)
        if f < 15000:
            out += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * (26 + 9 * ratio) / bright) / ratio ** 0.6
    click = rng.normal(size=t.size) * np.exp(-t * 900)
    return out * 0.4 + click * 0.5


def rattle(seconds, hits, low, high, shape, bright=1.0):
    out = np.zeros(int((seconds + 0.35) * RATE))
    for k in np.sort(shape(rng.random(hits))):
        s = link(0.25, rng.uniform(low, high), bright) * rng.uniform(0.35, 1.0)
        i = int(k * seconds * RATE)
        out[i:i + s.size] += s[: out.size - i]
    return out


def air(seconds, low, high, peak):
    """A whoosh: noise through a moving one-pole band."""
    n = int(seconds * RATE)
    x, k = rng.normal(size=n), np.linspace(0, 1, n)
    f = low + (high - low) * np.sin(np.pi * np.clip(k / (2 * peak), 0, 1))
    a = 1 - np.exp(-2 * np.pi * f / RATE)
    lp = hp = 0.0
    out = np.empty(n)
    for i in range(n):
        lp += a[i] * (x[i] - lp)
        hp += a[i] * 0.25 * (lp - hp)
        out[i] = lp - hp
    return out * np.exp(-((k - peak) / 0.22) ** 2) * 2.5


def thud(seconds, f):
    t = np.arange(int(seconds * RATE)) / RATE
    return np.sin(2 * np.pi * (f * t + 2.2 * (1 - np.exp(-t * 28)))) * np.exp(-t * 14)


def mix(*parts):
    n = max(int(at * RATE) + p.size for at, _, p in parts)
    out = np.zeros(n)
    for at, gain, p in parts:
        i = int(at * RATE)
        out[i:i + p.size] += p * gain
    return out


def save(name, x):
    x = np.tanh(x / np.abs(x).max() * 1.6)
    x[-800:] *= np.linspace(1, 0, 800)
    x = x / np.abs(x).max() * 0.8
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())


save("chain_lash", mix((0, 0.9, air(0.3, 500, 3800, 0.45)), (0.05, 0.5, rattle(0.16, 12, 1500, 3000, lambda r: r)), (0.13, 0.9, link(0.3, 1250, 1.3))))
save("chain_throw", mix((0, 0.7, air(0.4, 400, 2600, 0.3)), (0, 0.55, rattle(0.42, 26, 1300, 2900, lambda r: r ** 1.4))))
save("chain_pull", mix((0, 1.0, thud(0.4, 62)), (0, 1.0, link(0.4, 780, 2.0)), (0.03, 0.6, rattle(0.45, 24, 900, 2100, lambda r: r ** 1.7, 1.3))))
