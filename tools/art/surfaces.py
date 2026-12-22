"""Paints the tiling surfaces for the gear we model ourselves: cloth, brocade,
leather and worn metal. Everything here is plain arithmetic on seeded noise.
Usage: python3 tools/art/surfaces.py   (writes assets/figures/surface_*.png)"""
import os
import numpy as np
from PIL import Image

N = 512
OUT = os.path.join(os.path.dirname(__file__), "../../assets/figures")
y, x = np.mgrid[0:N, 0:N] / N


def cloud(seed, fx, fy, soft=1.0):
    """Tiling noise with about fx by fy features across the tile, -1 to 1."""
    f = np.fft.fft2(np.random.default_rng(seed).standard_normal((N, N)))
    ky, kx = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N, indexing="ij")
    f *= np.exp(-((kx / fx) ** 2 + (ky / fy) ** 2) * soft)
    n = np.fft.ifft2(f).real
    return np.clip(n / (n.std() * 2.2), -1, 1)


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, shade, height, depth):
    Image.fromarray((np.clip(shade, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/surface_{name}.png")
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * depth
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * depth
    n = np.stack([-dx, dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{OUT}/surface_{name}_n.png")


# Cloth: long hanging folds, a brushed mottle and a twill that shows up close.
folds = cloud(1, 9, 1.2) * 0.6 + cloud(2, 22, 2.5) * 0.4
mottle = cloud(3, 14, 14)
fray = cloud(4, 90, 12)
twill = np.sin((x + y) * 2 * np.pi * 96) * np.cos((x * 2 - y) * 2 * np.pi * 48)
cloth = 0.80 + folds * 0.06 + mottle * 0.06 + fray * 0.015 + twill * 0.05
save("cloth", cloth, folds * 4 + fray * 0.2 + twill * 0.45, 1.0)

# Brocade for the team colours: the same cloth with the broken ring woven in,
# every other row shifted by half.
motif = np.zeros((N, N))
for cx, cy in [(0.25, 0.25), (0.75, 0.25), (0.0, 0.75), (0.5, 0.75), (1.0, 0.75)]:
    px, py = x - cx, y - cy
    r = np.hypot(px, py)
    ang = np.arctan2(py, px)
    ring = step(0.022, 0.012, np.abs(r - 0.125)) * step(0.20, 0.30, np.abs(ang + 0.8))
    diamond = step(0.062, 0.050, np.abs(px) * 1.45 + np.abs(py))
    motif = np.maximum(motif, np.maximum(ring, diamond))
for cx, cy in [(0.0, 0.25), (0.5, 0.25), (1.0, 0.25), (0.25, 0.75), (0.75, 0.75)]:
    motif = np.maximum(motif, step(0.030, 0.020, np.abs(x - cx) + np.abs(y - cy)))
worn = motif * (0.7 + 0.3 * step(-0.6, 0.1, cloud(5, 20, 20)))
save("brocade", 0.66 + folds * 0.07 + mottle * 0.05 + fray * 0.015 + twill * 0.04 + worn * 0.09, folds * 4 + fray * 0.2 + twill * 0.35 + worn * 0.7, 1.0)

# Leather: creases where noise crosses zero, scuffs that catch the light.
crease = step(0.10, 0.0, np.abs(cloud(6, 16, 16))) * 0.6 + step(0.10, 0.0, np.abs(cloud(7, 34, 34))) * 0.4
grain = cloud(8, 120, 120)
scuff = step(0.55, 1.0, cloud(9, 26, 10))
save("leather", 0.74 + cloud(10, 6, 6) * 0.10 - crease * 0.12 + grain * 0.05 + scuff * 0.20, -crease * 1.2 + grain * 0.5, 1.0)

# Metal: hammer marks, dark pits and long scratches.
hammer = cloud(11, 20, 20)
pits = step(0.45, 0.95, cloud(12, 40, 40))
scratch = step(0.62, 1.0, cloud(13, 160, 5)) + step(0.66, 1.0, cloud(14, 6, 170))
save("metal", 0.80 + cloud(15, 5, 5) * 0.12 + hammer * 0.03 - pits * 0.03 + scratch * 0.12, hammer * 0.22 - pits * 0.10 + scratch * 0.10, 1.0)

# Mail: rows of linked rings, every other row shifted by half a ring.
ROWS = 16
row = np.floor(y * ROWS * 1.5)
u = (x * ROWS + 0.5 * (row % 2)) % 1.0 - 0.5
v = (y * ROWS * 1.5) % 1.0 - 0.5
ring = step(0.17, 0.05, np.abs(np.hypot(u, v * 0.72) - 0.34))
save("mail", 0.30 + ring * 0.55 + cloud(16, 8, 8) * 0.10, ring * 2.4, 1.0)

# Fur: short strokes that all hang the same way.
hair = cloud(17, 110, 9) * 0.6 + cloud(18, 50, 6) * 0.4
save("fur", 0.66 + hair * 0.30, hair * 3.0, 1.0)
