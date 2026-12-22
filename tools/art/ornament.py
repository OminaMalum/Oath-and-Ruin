"""Draws the ornament the figures wear: a running vine for borders and the
PactFall mark. Geometry only, no outside art. Read by tools/blender/bake.py.
Usage: python3 tools/art/ornament.py   (writes tools/art/ornament/*.png)"""
import math, os
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ornament")
os.makedirs(OUT, exist_ok=True)


def stroke(d, pts, w0, w1, wrap=0):
    """A line that tapers from w0 to w1, drawn as beads so it never breaks."""
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        r = w0 + (w1 - w0) * i / (n - 1)
        for o in ((-wrap, 0, wrap) if wrap else (0,)):
            d.ellipse((x - r + o, y - r, x + r + o, y + r), fill=255)


def leaf(d, x, y, a, l, w, wrap=0):
    pts = []
    for s in (1, -1):
        side = [(t / 12, s * math.sin(math.pi * (t / 12) ** .8) * w) for t in range(13)]
        pts += side if s > 0 else side[::-1]
    for o in ((-wrap, 0, wrap) if wrap else (0,)):
        d.polygon([(x + o + math.cos(a) * u * l - math.sin(a) * v, y + math.sin(a) * u * l + math.cos(a) * v) for u, v in pts], fill=255)


def vine():
    """One repeat is two curls, one up and one down, between two fine lines."""
    W, H = 2048, 1024
    im = Image.new("L", (W, H)); d = ImageDraw.Draw(im)
    for y, r in ((70, 26), (954, 26), (150, 9), (874, 9)): d.rectangle((0, y - r, W, y + r), fill=255)
    mid = H / 2
    stem = [(x, mid + 150 * math.sin(x / W * math.tau)) for x in range(0, W + 1, 4)]
    stroke(d, stem, 24, 24, W)
    for k, up in ((0, 1), (1, -1)):
        cx, cy = W * (.25 + .5 * k), mid - up * 40
        curl = []
        for i in range(260):
            t = i / 259; a = math.pi * (.95 - 2.7 * t); r = 235 * (1 - t) ** .8 + 26
            curl.append((cx + math.cos(a) * r * 1.15, cy + up * math.sin(a) * r))
        stroke(d, curl, 25, 12, W); d.ellipse((curl[-1][0] - 44, curl[-1][1] - 44, curl[-1][0] + 44, curl[-1][1] + 44), fill=255)
        for t, l in ((.10, 170), (.28, 160), (.46, 130)):
            i = int(t * 259); x, y = curl[i]; x2, y2 = curl[i + 1]; a = math.atan2(y2 - y, x2 - x)
            leaf(d, x, y, a + up * .9, l, 38, W)
        x, y = W * (.5 * k), mid
        leaf(d, x, y, up * .5, 260, 48, W); leaf(d, x, y, math.pi - up * 1.0, 220, 44, W)
    im.resize((512, 256), Image.LANCZOS).save(f"{OUT}/vine.png")


def mark():
    """The broken ring round a diamond, with rays and a fine outer line."""
    S = 2048; c = S / 2
    im = Image.new("L", (S, S)); d = ImageDraw.Draw(im)
    def ring(r, w, a0, a1, color=255):
        d.arc((c - r, c - r, c + r, c + r), a0, a1, fill=color, width=w)
    ring(990, 26, 0, 360)
    for i in range(36):
        a = math.radians(i * 10); long = i % 3 == 0
        r0, r1, w = 850, 945 if long else 905, .030 if long else .016
        d.polygon([(c + math.cos(a - w) * r0, c + math.sin(a - w) * r0), (c + math.cos(a) * r1, c + math.sin(a) * r1), (c + math.cos(a + w) * r0, c + math.sin(a + w) * r0)], fill=255)
    ring(810, 150, -52, 268); ring(752, 18, -52, 268, 90); ring(612, 16, -48, 264)
    for a, s in ((-52, 1), (268, -1)):  # the broken ends turn out into points
        t = math.radians(a); r = 735
        d.polygon([(c + math.cos(t) * (r - 75), c + math.sin(t) * (r - 75)), (c + math.cos(t - s * .22) * (r + 40), c + math.sin(t - s * .22) * (r + 40)), (c + math.cos(t) * (r + 75), c + math.sin(t) * (r + 75))], fill=255)
    for k, color in ((1.0, 255), (.70, 70), (.56, 255)):
        d.polygon([(c, c - 560 * k), (c + 250 * k, c), (c, c + 560 * k), (c - 250 * k, c)], fill=color)
    for s in (1, -1): d.polygon([(c + s * 285, c - 22), (c + s * 500, c), (c + s * 285, c + 22)], fill=255)
    im.resize((1024, 1024), Image.LANCZOS).save(f"{OUT}/mark.png")


vine(); mark()
