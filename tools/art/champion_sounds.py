"""Every champion's own sounds, built from struck bodies, plucked strings, fire and moving
air. No samples, no AI. Basic attacks and hits come in three takes so they never machine-gun.
python3 tools/art/champion_sounds.py [champion ...]"""
import os
import sys
import wave
import zlib

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/sounds")
rng = np.random.default_rng(1)


# ---- Building blocks --------------------------------------------------------

def span(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def env(points, seconds):
    """A shape drawn through (second, level) points."""
    x, y = zip(*points)
    return np.interp(span(seconds), x, y)


def air(seconds, freq, width, level):
    """Noise through a band that moves: `freq` in Hz, `width` in octaves, all drawn as points."""
    size, hop = 1024, 256
    n = int(seconds * RATE)
    out = np.zeros(n + size)
    win = np.hanning(size)
    f = np.fft.rfftfreq(size, 1 / RATE)[1:]
    xs, ys = zip(*freq)
    for i in range(0, n, hop):
        mid = np.exp(np.interp(i / RATE, xs, np.log(ys)))
        shape = np.concatenate([[0], np.exp(-0.5 * (np.log2(f / mid) / width) ** 2) * np.sqrt(300.0 / np.maximum(mid, 60.0))])
        grain = np.fft.irfft(np.fft.rfft(rng.normal(size=size)) * shape)
        out[i:i + size] += grain * win
    return out[:n] * env(level, seconds)[:n]


def body(seconds, pitch, ratios, ring, falls=1.0, soft=0.7):
    """Something struck: each partial dies at its own pace. `ring` is how long the lowest lasts."""
    t = span(seconds)
    out = np.zeros_like(t)
    for r in ratios:
        f = pitch * r * rng.uniform(0.985, 1.015)
        if f < 16000:
            out += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / (ring / r ** falls)) / r ** soft
    return out * np.minimum(t / 0.0008, 1.0) * np.clip((seconds - t) / (seconds * 0.3), 0, 1)


IRON = (1.0, 1.47, 2.09, 2.56, 3.39, 4.08, 5.31, 6.77)
BELL = (0.5, 1.0, 1.19, 1.5, 2.0, 2.51, 3.01, 4.17, 5.43)
WOOD = (1.0, 1.83, 2.71, 3.9)
GLASS = (1.0, 1.41, 2.76, 3.13, 5.4, 6.2, 8.9)
STONE = (1.0, 1.31, 1.77, 2.23, 2.9, 3.7)


def thump(seconds, low, drop=3.0, tight=16.0):
    t = span(seconds)
    phase = low * t + low * drop * (1 - np.exp(-t * 34)) / 34
    return np.sin(2 * np.pi * phase) * np.exp(-t * tight)


def click(seconds=0.02, sharp=700.0):
    t = span(seconds)
    return rng.normal(size=t.size) * np.exp(-t * sharp)


def grit(seconds, count, make, bias=1.0):
    """Many small events scattered through a stretch of time."""
    out = np.zeros(int((seconds + 0.6) * RATE))
    for k in rng.random(count) ** bias:
        s = make() * rng.uniform(0.25, 1.0)
        i = int(k * seconds * RATE)
        s = s[: out.size - i]
        out[i:i + s.size] += s
    return out


def crackle(seconds, count, bias=1.0):
    """Burning wood: tiny sharp pops."""
    return grit(seconds, count, lambda: body(0.03, rng.uniform(900, 4200), (1.0, 1.7), 0.004) + click(0.03, 1500) * 0.8, bias)


def flame(seconds, level, low=140, high=700):
    """The roar of a fire: low moving air that flutters."""
    t = span(seconds)
    wave_ = 1 + 0.45 * np.sin(2 * np.pi * (9 * t + 1.2 * np.sin(2 * np.pi * 2.3 * t)))
    return (air(seconds, [(0, high), (seconds, low)], 1.1, level) + 0.5 * air(seconds, [(0, high * 3), (seconds, low * 4)], 0.8, level)) * wave_


def pluck(seconds, pitch, bright=0.5, ring=0.99):
    """A string let go (Karplus and Strong)."""
    n = int(seconds * RATE)
    size = max(int(RATE / pitch), 4)
    line = rng.normal(size=size)
    for _ in range(int((1 - bright) * 6)):
        line = (line + np.roll(line, 1)) / 2
    turns = []
    for _ in range(n // size + 1):
        turns.append(line)
        line = ring * (0.5 * line + 0.5 * np.roll(line, 1))
    return np.concatenate(turns)[:n]


def tone(seconds, points, bend=0.0, rate=0.0, depth=0.0):
    """A sine that glides through (second, Hz) points, with frequency modulation for glassy edges."""
    t = span(seconds)
    f = np.exp(np.interp(t, [p[0] for p in points], np.log([p[1] for p in points])))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    return np.sin(phase + depth * np.sin(phase * rate) * np.exp(-t * bend))


def choir(seconds, notes, level):
    """Voices without words: saws through two vowels' worth of resonance."""
    n = int(seconds * RATE)
    out = np.zeros(n)
    t = span(seconds)
    for note in notes:
        for _ in range(4):
            f = note * rng.uniform(0.992, 1.008)
            wob = 0.12 * np.sin(2 * np.pi * rng.uniform(4.4, 5.8) * t + rng.uniform(0, 6))
            for h in range(1, 14):
                if f * h > 6000:
                    break
                form = np.exp(-((f * h - 520) / 240) ** 2) + 0.55 * np.exp(-((f * h - 980) / 260) ** 2) + 0.22 * np.exp(-((f * h - 2600) / 400) ** 2) + 0.03
                out += np.sin(2 * np.pi * f * h * t + wob * h + rng.uniform(0, 6)) * form / h ** 0.4
    return out / (len(notes) * 4) * env(level, seconds)


def mix(*parts):
    n = max(int(at * RATE) + p.size for at, _, p in parts)
    out = np.zeros(n)
    for at, gain, p in parts:
        i = int(at * RATE)
        out[i:i + p.size] += p * gain
    return out


def cut(x, low=None, high=None):
    """Takes away everything below `low` or above `high`, gently."""
    size = x.size + 8192  # room to ring out, or the end leaks into the start
    f = np.maximum(np.fft.rfftfreq(size, 1 / RATE), 1.0)
    g = np.ones_like(f)
    if low:
        g /= np.sqrt(1 + (low / f) ** 4)
    if high:
        g /= np.sqrt(1 + (f / high) ** 4)
    return np.fft.irfft(np.fft.rfft(x, size) * g, size)[: x.size]


def hall(x, seconds=0.5, wet=0.2, dark=2600):
    """The stone court answers."""
    t = span(seconds)
    tail = cut(rng.normal(size=t.size) * np.exp(-t * 6.0 / seconds), 180, dark)
    tail[: int(0.008 * RATE)] = 0
    tail /= np.sqrt((tail ** 2).sum())
    n = x.size + tail.size
    size = 1 << (n - 1).bit_length()
    wash = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)[:n]
    out = wash * wet * 1.6
    out[: x.size] += x
    return out


def save(name, x, loud=0.8, drive=1.4, seamless=False):
    x = cut(x, 32)
    x = np.tanh(x / np.abs(x).max() * drive)
    # Cut the silence off the end, then fade the last breath.
    live = np.nonzero(np.abs(x) > 0.004)[0]
    x = x[: live[-1] + 1]
    fade = min(int(0.03 * RATE), x.size // 3)
    if not seamless:
        x[-fade:] *= np.linspace(1, 0, fade)
    x = x / np.abs(x).max() * loud
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print("%-26s %.2f s" % (name, x.size / RATE))


def takes(name, make, n=3, **kw):
    for i in range(n):
        save("%s_%d" % (name, i), make(), **kw)


# ---- The champions ----------------------------------------------------------

def oathwarden():
    """A door of black iron: slow air, a hum in the plate, hinges and bolts."""
    def groan(seconds, pitch, level):
        t = span(seconds)
        stick = 1 + 0.6 * np.sign(np.sin(2 * np.pi * np.cumsum(env([(0, 26), (seconds, 48)], seconds)) / RATE))
        return cut(body(seconds, pitch, IRON, 3.0) * stick * env(level, seconds), 60, 2400) + 0 * t

    def latch(pitch=520):
        return mix((0, 0.8, click(0.03, 500)), (0, 0.7, body(0.25, pitch, IRON, 0.05)), (0.055, 1.0, click(0.03, 420)), (0.055, 0.9, body(0.3, pitch * 0.72, IRON, 0.07)))

    def slam(pitch=88, ring=0.4):
        return mix((0, 1.3, thump(0.6, 46, 4.0, 9.0)), (0, 0.55, body(0.9, pitch, IRON, ring)), (0, 0.8, cut(click(0.12, 60), 90, 1900)), (0.012, 0.3, body(0.3, 210, WOOD, 0.06)))

    def swing():
        p = rng.uniform(0.92, 1.08)
        return mix((0, 1.0, air(0.44, [(0, 110 * p), (0.2, 620 * p), (0.44, 150)], 0.75, [(0, 0), (0.17, 1), (0.25, 0.7), (0.44, 0)])),
                (0.05, 0.10, body(0.5, 104 * p, IRON, 0.22) * env([(0, 0), (0.1, 1), (0.5, 0)], 0.5)))

    takes("oathwarden_swing", swing, loud=0.7)
    save("oathwarden_knock", hall(mix((0, 0.45, swing()), (0.09, 1.2, slam(82, 0.5)), (0.10, 0.5, grit(0.3, 30, lambda: body(0.05, rng.uniform(300, 1500), STONE, 0.01), 2.0))), 0.6, 0.2))
    takes("oathwarden_step", lambda: mix((0, 1.0, thump(0.2, 68, 2, 22)), (0, 0.4, cut(click(0.06, 110), 200, 2600)), (0.02, 0.16, body(0.2, rng.uniform(700, 1100), IRON, 0.03))), loud=0.6)
    takes("oathwarden_hit", lambda: mix((0, 1.1, thump(0.28, 64, 4.0, 18)), (0, 0.5, body(0.45, rng.uniform(150, 185), IRON, 0.12)), (0, 0.7, cut(click(0.09, 70), 300, 4200))))
    save("breach", hall(mix((0, 0.5, latch(430)), (0.02, 1.0, air(0.55, [(0, 140), (0.25, 520), (0.55, 120)], 0.8, [(0, 0.2), (0.12, 1), (0.4, 0.6), (0.55, 0)])),
            (0.03, 0.8, thump(0.3, 52)), (0.17, 0.7, thump(0.3, 50)), (0.31, 0.8, thump(0.35, 47))), 0.5, 0.15))
    save("threshold", hall(mix((0, 0.5, air(0.12, [(0, 900), (0.12, 200)], 0.8, [(0, 0), (0.08, 1), (0.12, 0)])), (0.07, 1.1, slam(74, 0.7)), (0.26, 0.65, latch(470))), 0.7, 0.22))
    save("clear_the_hall", hall(mix((0, 1.2, air(0.75, [(0, 80), (0.28, 780), (0.75, 110)], 0.9, [(0, 0), (0.22, 1), (0.42, 0.6), (0.75, 0)])),
            (0.05, 0.16, body(1.0, 78, IRON, 0.7) * env([(0, 0), (0.18, 1), (1.0, 0)], 1.0)), (0.24, 0.8, thump(0.5, 40, 2.0, 9))), 0.6, 0.18))
    save("last_door_begin", hall(mix((0, 1.0, groan(0.62, 92, [(0, 0), (0.35, 0.8), (0.55, 1), (0.62, 0)])), (0, 0.5, air(0.6, [(0, 90), (0.6, 420)], 0.8, [(0, 0), (0.55, 1), (0.6, 0)]))), 0.5, 0.2))
    doors = [(0, 0.9, slam(104, 0.9)), (0, 0.45, body(2.2, 147, BELL, 1.2))]
    doors += [(0.05 + i * 0.047, 0.5 * 0.9 ** i, slam(rng.uniform(95, 140), 0.25)) for i in range(9)]
    save("last_door", hall(mix(*doors), 1.4, 0.3), drive=2.0)


def ruinscribe():
    """Glass, ink and a law read aloud."""
    def shards(seconds, count, low=1500, high=5200, bias=1.6):
        return grit(seconds, count, lambda: body(0.25, rng.uniform(low, high), GLASS, 0.05), bias)

    def bolt():
        p = rng.uniform(0.94, 1.06)
        return mix((0, 0.8, tone(0.22, [(0, 1500 * p), (0.22, 420 * p)], 14, 1.41, 3.2) * env([(0, 0), (0.006, 1), (0.22, 0)], 0.22)),
                (0, 0.6, air(0.22, [(0, 3200), (0.22, 900)], 0.6, [(0, 0), (0.02, 1), (0.22, 0)])), (0, 0.4, thump(0.14, 120)))

    takes("ruinscribe_cast", bolt, loud=0.65)
    takes("ruinscribe_hit", lambda: mix((0, 0.8, shards(0.08, 9)), (0, 0.8, thump(0.16, 130, 3, 30)), (0, 0.5, click(0.04, 180))), loud=0.75)
    quill = lambda: air(0.09, [(0, 2600), (0.09, 4400)], 0.35, [(0, 0), (0.02, 1), (0.07, 0.6), (0.09, 0)])
    save("binding_glyph", hall(mix((0, 0.9, quill()), (0.10, 0.8, quill()), (0.19, 1.0, quill()), (0.02, 0.35, tone(0.5, [(0, 330), (0.5, 660)], 2, 2.0, 1.2) * env([(0, 0), (0.3, 1), (0.5, 0)], 0.5))), 0.5, 0.25), loud=0.65)
    save("binding_glyph_land", hall(mix((0, 1.0, thump(0.4, 70, 4, 11)), (0, 0.9, shards(0.22, 26, 900, 3600)), (0, 0.45, body(0.9, 392, GLASS, 0.35)), (0, 0.4, cut(click(0.1, 60), 200, 3000))), 0.7, 0.25))
    save("unmaking_lance_begin", mix((0, 0.8, tone(0.42, [(0, 220), (0.42, 1320)], 0, 1.5, 1.8) * env([(0, 0), (0.38, 1), (0.42, 0)], 0.42)), (0, 0.8, air(0.42, [(0, 500), (0.42, 5200)], 0.5, [(0, 0), (0.38, 1), (0.42, 0)]))), loud=0.5)
    save("unmaking_lance", hall(mix((0, 1.0, tone(0.5, [(0, 2600), (0.06, 900), (0.5, 180)], 7, 1.41, 5.0) * env([(0, 1), (0.1, 0.7), (0.5, 0)], 0.5)), (0, 0.9, click(0.12, 60)), (0, 1.0, thump(0.4, 58, 5, 11)), (0.03, 0.5, shards(0.3, 20, 2200, 6500))), 0.7, 0.25), drive=1.9)
    suck = air(0.16, [(0, 500), (0.16, 4200)], 0.6, [(0, 0), (0.13, 1), (0.16, 0)])
    save("fold_step", mix((0, 1.0, suck), (0.13, 0.9, thump(0.2, 96, 6, 22)), (0.14, 0.5, shards(0.1, 10, 2600, 6000)), (0.14, 0.6, air(0.3, [(0, 3600), (0.3, 500)], 0.6, [(0, 1), (0.3, 0)]))), loud=0.7)
    save("clause", hall(mix((0, 0.8, body(0.8, 587, GLASS, 0.35)), (0.05, 0.7, body(0.8, 880, GLASS, 0.3)), (0, 0.6, shards(0.15, 14))), 0.6, 0.3), loud=0.7)
    save("unmaking_word_begin", hall(mix((0, 1.0, choir(0.75, (110, 164.8, 220), [(0, 0), (0.45, 1), (0.75, 0)])), (0, 0.10, tone(0.6, [(0, 55), (0.6, 82)]) * env([(0, 0), (0.4, 1), (0.6, 0)], 0.6))), 0.8, 0.35))
    save("unmaking_word_land", hall(mix((0, 1.6, thump(1.2, 38, 6, 4.5)), (0, 0.9, cut(click(0.5, 14), 60, 1600)), (0, 0.8, shards(0.5, 60, 700, 4200, 2.2)), (0, 0.8, choir(1.3, (55, 110, 130.8, 164.8), [(0, 1), (0.3, 0.7), (1.3, 0)])), (0.02, 0.5, body(1.4, 131, GLASS, 0.9))), 1.4, 0.3), drive=2.2)


def thornwright():
    """Yew, gut string, feathers and briar."""
    def creak(seconds, count, low, high):
        return grit(seconds, count, lambda: body(0.05, rng.uniform(low, high), WOOD, 0.012) + 0.3 * click(0.05, 900), 1.0)

    def loose(pitch=165, weight=1.0):
        p = pitch * rng.uniform(0.95, 1.05)
        return mix((0, 1.0, pluck(0.35, p, 0.65, 0.90)), (0, 0.8 * weight, thump(0.12, 95, 3, 34)), (0, 0.35, body(0.1, 620, WOOD, 0.02)),
                (0.008, 0.9, air(0.2, [(0, 1700), (0.05, 3400), (0.2, 1500)], 0.45, [(0, 0), (0.02, 1), (0.2, 0)])))

    takes("thornwright_loose", loose, loud=0.7)
    takes("thornwright_hit", lambda: mix((0, 1.0, body(0.2, rng.uniform(280, 360), WOOD, 0.035)), (0, 0.9, thump(0.14, 110, 3, 32)), (0, 0.6, click(0.03, 240)), (0.01, 0.35, pluck(0.2, rng.uniform(80, 105), 0.4, 0.93))), loud=0.75)
    save("heartseeker_begin", mix((0, 0.9, creak(0.62, 60, 240, 900)), (0, 0.5, tone(0.68, [(0, 95), (0.68, 190)], 0, 2.0, 1.0) * env([(0, 0), (0.6, 0.6), (0.68, 0)], 0.68)), (0.1, 0.5, air(0.58, [(0, 900), (0.58, 3000)], 0.5, [(0, 0), (0.5, 1), (0.58, 0)]))), loud=0.55)
    save("heartseeker", hall(mix((0, 1.3, loose(98, 1.6)), (0, 1.0, thump(0.4, 54, 5, 11)), (0, 0.6, click(0.08, 80)), (0.01, 1.2, air(0.55, [(0, 1200), (0.08, 4200), (0.55, 900)], 0.5, [(0, 0), (0.04, 1), (0.2, 0.5), (0.55, 0)]))), 0.8, 0.22), drive=1.8)
    save("heartseeker_hit", hall(mix((0, 1.2, thump(0.35, 62, 5, 13)), (0, 1.0, body(0.3, 210, WOOD, 0.07)), (0, 0.8, click(0.09, 90)), (0.01, 0.5, creak(0.2, 18, 500, 1600))), 0.5, 0.18))
    save("bramble", mix((0, 0.6, air(0.25, [(0, 700), (0.25, 2200)], 0.6, [(0, 0), (0.12, 1), (0.25, 0)])), (0.04, 0.8, creak(0.25, 22, 400, 1500))), loud=0.6)
    save("bramble_land", mix((0, 0.8, thump(0.3, 72, 3, 14)), (0, 1.0, creak(0.55, 80, 180, 1100)), (0, 0.6, grit(0.4, 46, lambda: click(0.03, 500), 1.3)), (0, 0.5, air(0.5, [(0, 400), (0.5, 1600)], 0.7, [(0, 0), (0.1, 1), (0.5, 0)]))))
    save("hunters_roll", mix((0, 0.9, air(0.34, [(0, 500), (0.14, 1500), (0.34, 450)], 0.7, [(0, 0), (0.1, 1), (0.34, 0)])), (0.02, 0.5, grit(0.28, 50, lambda: air(0.03, [(0, 4500), (0.03, 3000)], 0.5, [(0, 1), (0.03, 0)]))), (0.2, 0.6, thump(0.16, 80, 2, 24))), loud=0.6)
    save("thornstorm_begin", mix((0, 0.9, creak(0.45, 44, 260, 1000)), (0, 0.5, air(0.5, [(0, 600), (0.5, 2400)], 0.6, [(0, 0), (0.45, 1), (0.5, 0)]))), loud=0.5)
    save("thornstorm", hall(mix(*[(i * 0.035, 0.9 - i * 0.08, loose(rng.uniform(130, 190))) for i in range(6)]), 0.6, 0.18))
    def rain():
        return mix((0, 0.9, grit(0.26, 16, lambda: body(0.12, rng.uniform(240, 520), WOOD, 0.03) + click(0.12, 260))), (0, 0.7, air(0.3, [(0, 3600), (0.3, 1100)], 0.5, [(0, 1), (0.3, 0)])), (0.03, 0.8, thump(0.25, 74, 3, 17)))
    takes("thornstorm_land", rain)


def lanternkeeper():
    """A small brass bell, and a flame that is kept, not thrown."""
    def spark():
        p = rng.uniform(0.96, 1.04)
        return mix((0, 0.8, flame(0.22, [(0, 0), (0.02, 1), (0.22, 0)], 260, 1400)), (0, 0.30, body(0.4, 1046 * p, BELL, 0.12)), (0, 0.4, thump(0.12, 130, 2, 30)))

    takes("lanternkeeper_cast", spark, loud=0.62)
    takes("lanternkeeper_hit", lambda: mix((0, 0.8, thump(0.16, 120, 3, 28)), (0, 0.8, flame(0.16, [(0, 1), (0.16, 0)], 300, 1800)), (0, 0.6, crackle(0.12, 12)), (0, 0.15, body(0.3, 1568, BELL, 0.08))), loud=0.72)
    save("searing_light_begin", mix((0, 1.0, flame(0.38, [(0, 0), (0.34, 1), (0.38, 0)], 700, 220)), (0, 0.4, tone(0.38, [(0, 392), (0.38, 784)]) * env([(0, 0), (0.34, 1), (0.38, 0)], 0.38))), loud=0.45)
    save("searing_light", hall(mix((0, 1.1, flame(0.55, [(0, 0.2), (0.03, 1), (0.55, 0)], 160, 2400)), (0, 0.9, thump(0.35, 66, 5, 12)), (0, 0.45, body(1.0, 784, BELL, 0.4)), (0.03, 0.4, crackle(0.4, 26))), 0.8, 0.25), drive=1.7)
    hand = lambda p: body(1.5, p, BELL, 0.7, 0.8)
    save("lantern_light", mix((0, 0.8, hand(784)), (0, 0.5, flame(0.3, [(0, 0), (0.05, 1), (0.3, 0)], 200, 800))), loud=0.55)
    save("lantern_light_land", hall(mix((0, 0.5, hand(523.3)), (0.09, 0.45, hand(659.3)), (0.18, 0.45, hand(784)), (0, 0.6, flame(0.6, [(0, 0), (0.08, 1), (0.6, 0)], 160, 700))), 1.0, 0.3), loud=0.6)
    save("lead_home", hall(mix((0, 0.6, hand(587.3)), (0.10, 0.6, hand(880)), (0, 0.8, air(0.5, [(0, 500), (0.5, 1900)], 0.6, [(0, 0), (0.18, 1), (0.5, 0)]))), 0.8, 0.28), loud=0.65)
    save("returning_flame_begin", hall(mix((0, 0.8, flame(0.55, [(0, 0), (0.5, 1), (0.55, 0)], 600, 160)), (0, 0.8, choir(0.7, (196, 293.7), [(0, 0), (0.5, 1), (0.7, 0)]))), 0.8, 0.3), loud=0.6)
    save("returning_flame", hall(mix((0, 0.8, body(3.0, 294, BELL, 1.6, 0.8)), (0, 0.4, body(2.0, 588, BELL, 1.0, 0.8)), (0, 1.1, flame(1.1, [(0, 0.3), (0.06, 1), (1.1, 0)], 120, 1600)), (0, 1.2, thump(0.7, 48, 5, 7)),
            (0.05, 0.9, choir(1.6, (196, 246.9, 293.7, 392), [(0, 0), (0.15, 1), (1.6, 0)])), (0.05, 0.35, crackle(0.8, 50))), 1.4, 0.32), drive=1.8)


def ashrunner():
    """Two short blades and whatever is still burning."""
    def cutting(p=1.0):
        return air(0.17, [(0, 1500 * p), (0.06, 5200 * p), (0.17, 2100 * p)], 0.42, [(0, 0), (0.05, 1), (0.09, 0.5), (0.17, 0)])

    def ring(p, long=0.12):
        return body(0.5, p, (1.0, 2.76, 5.4), long)

    takes("ashrunner_cut", lambda: mix((0, 1.0, cutting(rng.uniform(0.85, 1.15))), (0.04, 0.10, ring(rng.uniform(2300, 2900)))), loud=0.6)
    save("ashrunner_cross", mix((0, 0.9, cutting(0.8)), (0.07, 1.0, cutting(1.15)), (0.08, 0.16, ring(2500, 0.2)), (0.02, 0.6, air(0.3, [(0, 400), (0.12, 1300), (0.3, 500)], 0.7, [(0, 0), (0.1, 1), (0.3, 0)]))), loud=0.7)
    takes("ashrunner_hit", lambda: mix((0, 1.0, air(0.1, [(0, 5200), (0.1, 1600)], 0.6, [(0, 1), (0.03, 0.6), (0.1, 0)])), (0, 0.9, thump(0.12, 140, 3, 38)), (0, 0.22, ring(rng.uniform(1900, 2400), 0.06)), (0, 0.5, click(0.03, 300))), loud=0.75)
    save("ember_knife", mix((0, 0.9, cutting(1.1)), (0.02, 0.8, flame(0.4, [(0, 0), (0.04, 1), (0.4, 0)], 300, 1700)), (0.03, 0.35, crackle(0.3, 20)), (0, 0.15, ring(2700))), loud=0.7)
    save("cinder_dash", mix((0, 1.1, flame(0.5, [(0, 0.1), (0.05, 1), (0.22, 0.6), (0.5, 0)], 170, 1500)), (0, 0.8, thump(0.25, 74, 5, 17)), (0.02, 0.6, cutting(0.7)), (0.05, 0.4, crackle(0.4, 34, 0.8))))
    save("ash_veil", mix((0, 1.0, thump(0.35, 60, 4, 13)), (0, 1.1, air(0.8, [(0, 900), (0.8, 180)], 0.9, [(0, 0.2), (0.04, 1), (0.25, 0.5), (0.8, 0)])), (0.05, 0.35, crackle(0.7, 44))), loud=0.7)
    save("seam", mix((0, 0.8, ring(1760, 0.3)), (0, 0.9, cutting(1.0)), (0, 0.8, thump(0.2, 84, 4, 22))), loud=0.7)
    save("last_debt_begin", mix((0, 0.7, ring(1480, 0.5)), (0, 0.9, flame(0.32, [(0, 0), (0.29, 1), (0.32, 0)], 900, 200))), loud=0.55)
    save("last_debt", mix((0, 1.1, flame(0.6, [(0, 0.3), (0.05, 1), (0.6, 0)], 130, 1900)), (0, 1.0, thump(0.4, 56, 5, 11)), (0, 0.8, cutting(0.6))))
    save("last_debt_hit", hall(mix((0, 1.0, cutting(0.75)), (0.075, 1.1, cutting(1.0)), (0.08, 0.35, ring(1320, 0.7)), (0.08, 1.4, thump(0.6, 48, 6, 8)), (0.08, 0.8, click(0.12, 50)), (0.1, 0.7, flame(0.8, [(0, 1), (0.8, 0)], 120, 1500)), (0.12, 0.4, crackle(0.7, 46))), 0.8, 0.22), drive=2.0)


def chainbound():
    """Forged links under load."""
    link = lambda: body(0.25, rng.uniform(1300, 2900), (1.0, 1.58, 2.31, 3.17, 4.43), 0.035) + 0.4 * click(0.25, 900)
    big = lambda: body(0.4, rng.uniform(520, 900), IRON, 0.09) + 0.4 * click(0.4, 500)

    def lash():
        p = rng.uniform(0.9, 1.1)
        return mix((0, 0.9, air(0.26, [(0, 420), (0.12, 3000 * p), (0.26, 800)], 0.6, [(0, 0), (0.11, 1), (0.26, 0)])), (0.02, 0.35, grit(0.16, 12, link)), (0.12, 0.9, click(0.03, 260)), (0.12, 0.5, big()))

    takes("chainbound_lash", lash, loud=0.7)
    save("chainbound_lash_big", hall(mix((0, 1.0, lash()), (0.12, 1.0, thump(0.4, 58, 5, 11)), (0.12, 0.9, click(0.08, 70)), (0.12, 0.8, big()), (0.15, 0.4, grit(0.3, 20, link, 1.6))), 0.6, 0.2), drive=1.8)
    takes("chainbound_hit", lambda: mix((0, 1.0, thump(0.18, 92, 4, 24)), (0, 0.6, big()), (0, 0.7, cut(click(0.07, 90), 250, 5000)), (0.02, 0.3, grit(0.1, 6, link))))
    save("debt_collector_hit", hall(mix((0, 1.1, thump(0.4, 58, 5, 12)), (0, 1.0, body(0.8, 310, IRON, 0.3)), (0, 0.8, click(0.06, 110)), (0.04, 0.6, grit(0.35, 26, link, 1.5))), 0.5, 0.2))
    save("break_the_seal", hall(mix((0, 1.1, air(0.5, [(0, 300), (0.25, 1700), (0.5, 400)], 0.7, [(0, 0), (0.2, 1), (0.5, 0)])), (0, 0.55, grit(0.4, 44, link, 0.8)), (0.3, 1.0, thump(0.35, 60, 4, 13)), (0.3, 0.8, big())), 0.6, 0.18))
    save("covenant_severed_begin", hall(mix((0, 0.7, grit(0.42, 40, link, 0.6)), (0, 0.8, choir(0.55, (92.5, 98), [(0, 0), (0.4, 1), (0.55, 0)])), (0, 0.6, air(0.42, [(0, 200), (0.42, 900)], 0.7, [(0, 0), (0.38, 1), (0.42, 0)]))), 0.6, 0.25), loud=0.65)
    save("covenant_severed_land", hall(mix((0, 0.8, grit(0.28, 70, link, 0.7)), (0.24, 1.6, thump(1.0, 42, 6, 6)), (0.24, 0.9, body(1.6, 146, IRON, 0.8)), (0.24, 0.9, cut(click(0.4, 18), 60, 2200)), (0.27, 0.5, grit(0.6, 40, big, 1.8))), 1.2, 0.28), drive=2.1)


def colossus():
    """The court's own stone, walking."""
    rock = lambda: body(0.2, rng.uniform(160, 900), STONE, 0.03) + 0.5 * click(0.2, 200)
    takes("colossus_step", lambda: mix((0, 1.4, thump(0.5, 40, 4, 9)), (0, 0.6, cut(click(0.2, 30), 60, 900)), (0.03, 0.35, grit(0.3, 14, rock, 1.5))), loud=0.8)
    takes("stone_hit", lambda: mix((0, 0.8, thump(0.16, 90, 3, 28)), (0, 1.0, body(0.2, rng.uniform(420, 620), STONE, 0.03)), (0, 0.7, cut(click(0.06, 120), 500, 7000)), (0.02, 0.35, grit(0.2, 9, rock, 1.6))), loud=0.7)
    save("colossus_lift", hall(mix((0, 1.0, grit(0.7, 90, rock, 0.8)), (0, 1.0, air(0.8, [(0, 60), (0.8, 190)], 0.8, [(0, 0), (0.6, 1), (0.8, 0)])), (0, 0.5, choir(0.9, (55, 58.3), [(0, 0), (0.6, 1), (0.9, 0)]))), 0.8, 0.25), loud=0.75)
    save("colossus_slam", hall(mix((0, 1.8, thump(1.2, 34, 6, 5)), (0, 1.1, cut(click(0.5, 13), 50, 1500)), (0, 0.8, grit(0.9, 90, rock, 2.2))), 1.3, 0.28), drive=2.2)


def blows():
    """The weight under every blow the player lands or takes: felt more than heard."""
    takes("blow_light", lambda: mix((0, 1.2, thump(0.17, rng.uniform(74, 84), 3.5, 24)), (0, 0.35, cut(click(0.04, 120), 120, 1400))), loud=0.7)
    takes("blow_heavy", lambda: mix((0, 1.5, thump(0.42, rng.uniform(44, 50), 5, 10)), (0, 0.5, cut(click(0.12, 40), 70, 1100))), loud=0.85, drive=1.8)
    # The falls behind the Font: a loop with no seam to hear.
    n = air(6.6, [(0, 420), (3, 520), (6.6, 420)], 1.3, [(0, 1), (6.6, 1)]) + 0.5 * air(6.6, [(0, 1900), (6.6, 1900)], 0.9, [(0, 1), (6.6, 1)])
    lap = int(0.6 * RATE); ramp = np.linspace(0, 1, lap)
    n[:lap] = n[:lap] * ramp + n[-lap:] * (1 - ramp)
    save("falls", n[:-lap], loud=0.5, drive=1.0, seamless=True)


ALL = [blows, oathwarden, ruinscribe, thornwright, lanternkeeper, ashrunner, chainbound, colossus]
if __name__ == "__main__":
    for make in ALL:
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]:
            rng = np.random.default_rng(zlib.crc32(make.__name__.encode()))
            make()
