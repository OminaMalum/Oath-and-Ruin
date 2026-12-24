"""Builds every figure in the game. Run:
  python figures.py [name ...]            writes assets/figures/<name>.glb
Judge the result from the game camera (tools/shot.gd), not from up close."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from forge import *
from mathutils import Euler
import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
rad = math.radians


def sides():
    return ((1, "l"), (-1, "r"))


def weapon(f, part, bone, at, build, aim=(0, -1, 0), roll=0.0):
    """Build a weapon along +Z at the origin, then lay it in the hand."""
    n = len(f.gear); build()
    M = Matrix.Translation(at) @ Vector(aim).to_track_quat("Z", "X").to_matrix().to_4x4() @ Matrix.Rotation(roll, 4, "Z")
    for o in f.gear[n:]:
        o.data.transform(M); o["part"] = part
        o.vertex_groups.clear()
        g = o.vertex_groups.new(name=bone); g.add(range(len(o.data.vertices)), 1, "REPLACE")


def fist(f, s, side):
    h, m = f.at(f"hand_{side}"), f.at(f"middle_01_{side}")
    p = h.lerp(m, .92); return Vector((p.x, p.y - .005, p.z - .038))


def strap(f, at):
    """A bone for a shield on the left forearm. The game turns it about its own
    face so the top stays up whatever the arm does (posture.gd)."""
    f.chain("shield", "lowerarm_l", [at, at + Vector((0, 0, .1))])


def cloak(f, wide, top_z, hem_z, y, back, name="cape", mat="team", n=4, links=5, trim="gold", hem=.02, border=False, etch="", band=.05, across=5, rows=14, folds=.022):
    cols = []
    for i in range(n):
        k = i / (n - 1) * 2 - 1
        a = k * 1.05
        top = (wide * .62 * math.sin(a) / math.sin(1.05), y - .055 * (1 - math.cos(a)) * 2.2, top_z - .02 * abs(k))
        mid = (wide * .95 * k, y + back * .55 - .05 * abs(k), (top_z + hem_z) * .5 + .12)
        bot = (wide * 1.12 * k, y + back - .07 * abs(k), hem_z + .03 * abs(k))
        cols.append((top, mid, bot))
    return f.sheet(cols, mat, name, "spine_03", links=links, rows=rows, folds=folds, hem=hem, trim=trim, border=border, etch=etch, band=band, across=across)


def mark(f, cape, z, r, mat="gold", x=0):
    """The PactFall mark sewn on a cape, so it folds with the cloth. The one
    sign the player reads on a champion's back all match long."""
    n = len(f.gear)
    f.tube([(r * math.cos(t), 0, r * math.sin(t)) for t in [rad(70 + i * 320 / 28) for i in range(29)]], r * .14, mat, seg=5)
    f.prism([(0, r * .7), (r * .33, 0), (0, -r * .7), (-r * .33, 0)], .020, mat, bevel=.004)
    for o in f.gear[n:]:
        for v in o.data.vertices:
            v.co.z += z; v.co.x += x
            hit, at, _, _ = cape.ray_cast(Vector((v.co.x, 2, v.co.z)), Vector((0, -1, 0)))
            v.co.y = v.co.y * .7 + (at.y if hit else .25) + .012
        f.stitch(o, cape)


def greave(f, s, sd, mat, knee, trim, color=None, top=.45):
    """A shaped shin guard and a closed knee: never an open tube."""
    calf = "calf_" + sd
    f.ball((s * .093, -.022, .498), .068, knee, calf, scale=(1, .98, 1.15), sub=3)
    f.prism([(-.012, .062), (.012, .062), (.026, .01), (0, -.070), (-.026, .01)], .018, trim, calf, M=Matrix.Translation((s * .093, -.090, .505)), bevel=.005)
    f.shell([(top, s * .094, .052, .086, .102, .014), (.40, s * .094, .058, .080, .096, .016), (.335, s * .093, .066, .080, .096, .020), (.25, s * .090, .066, .068, .082, .020), (.16, s * .089, .060, .054, .064, .014), (.11, s * .089, .056, .050, .060, .008)], mat, calf, nu=30, nv=16, etch="t", band=.038, color=color)
    for z, rx, ry in ((top, .091, .107), (.114, .055, .065)):
        f.loft([(z - .007, s * .092, .055, rx, ry, .012), (z + .007, s * .092, .055, rx, ry, .012)], trim, calf, seg=24, thick=.004, caps=False)


def almond(f, s, at, l=.030, h=.011, tilt=9):
    """A lit eye: long, pointed and level enough to look back at you."""
    pts = [(-l, -.25 * h), (-.45 * l, .75 * h), (.25 * l, h), (l, .45 * h), (.35 * l, -.7 * h), (-.4 * l, -.8 * h)]
    f.prism(pts if s > 0 else [(-x, y) for x, y in reversed(pts)], .012, "glow", "Head", M=Matrix.Translation(at) @ Matrix.Rotation(rad(24 * s), 4, "Z") @ Matrix.Rotation(rad(-tilt * s), 4, "Y"))


def wraps(f, bone, axis, a, b, turns, r0, r1, mat, color=None, w=.014):
    """Cloth or strap wound round a limb from a to b, each turn over the last."""
    a, b = Vector(a), Vector(b)
    for i in range(turns):
        k = (i + .5) / turns; q = a.lerp(b, k); r = r0 + (r1 - r0) * k; j = .004 * (i % 2)
        c = [q.x, q.y, q.z]; n = "xyz".index(axis); o1 = [c[m] for m in range(3) if m != n]
        tilt = Matrix.Translation(q) @ Matrix.Rotation(rad(9 if i % 2 else -7), 4, "Y" if axis != "y" else "X") @ Matrix.Translation(-q)
        o = f.loft([(c[n] - w, *o1, r + j, r + j), (c[n] + w, *o1, r + j + .002, r + j + .002)], mat, bone, axis=axis, seg=22, thick=.006, caps=False, color=color, bevel=.002)
        o.data.transform(tilt)


def seal(f, bone, M, r=.05, mat="gold"):
    """The PactFall mark: a broken ring round a diamond."""
    n = len(f.gear)
    pts = [(r * math.cos(t), 0, r * math.sin(t)) for t in [rad(70 + i * 320 / 20) for i in range(21)]]
    f.tube(pts, r * .1, mat, bone, seg=5)
    f.prism([(0, r * .72), (r * .26, 0), (0, -r * .72), (-r * .26, 0)], r * .22, mat, bone, bevel=r * .05)
    for o in f.gear[n:]: o.data.transform(M)


def slim_legs(f, body, k=.8, top=1.02):
    """Thin the legs under plate or skirts, so they never show through."""
    for o in body:
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            if .10 < p.z < top:
                a, b = f.at("thigh_l"), f.at("calf_l"); c = f.at("foot_l")
                a, b, c = [Vector((abs(q.x) * (1 if p.x > 0 else -1), q.y, q.z)) for q in (a, b, c)]
                hi, lo = (a, b) if p.z > b.z else (b, c)
                t = max(0, min(1, (hi.z - p.z) / max(hi.z - lo.z, 1e-6))); axis = hi.lerp(lo, t)
                w = k + (1 - k) * max(0, min(1, (p.z - (top - .12)) / .12))
                p.x, p.y = axis.x + (p.x - axis.x) * w, axis.y + (p.y - axis.y) * w
                v.co = o.matrix_world.inverted() @ p


# ---------------------------------------------------------------------------

def oathwarden():
    """A gaoler, not a knight: soot black iron, a torn cloak, and for a sword the
    last standing plank of the door he swore to hold."""
    reset()
    COLORS.update(steel=((.21, .215, .235), .7, .62, 0), darksteel=((.125, .13, .15), .65, .66, 0), gold=((.36, .26, .18), .75, .58, 0))
    arm, body = bring(OUTFIT + "Outfits/Male_Ranger.gltf", drop=("Hood", "Pauldron", "Bracer", "KneePads"))
    recolor("Ranger_BaseColor", lambda c: (lambda g: np.stack([g * .62, g * .60, g * .62], 1))(c.mean(1)) )
    f = Figure(arm, body, "oathwarden")
    slim_legs(f, body, .82, .98)
    P = .018
    rnd = random.Random(5)
    # Helm: a pointed barbute with a separate visor, breaths and a swept plume.
    f.loft([(1.53, 0, .005, .100, .120, .02), (1.60, 0, -.002, .110, .130, .03), (1.70, 0, 0, .120, .140, .028), (1.78, 0, .004, .115, .134, .018), (1.85, 0, .012, .088, .106, .010), (1.90, 0, .018, .046, .058), (1.922, 0, .022, .004, .005)],
           "steel", "Head", seg=32, bevel=.004)
    f.loft([(1.522, 0, .005, .108, .128, .018), (1.542, 0, .005, .107, .127, .02)], "gold", "Head", seg=32, bevel=.004)
    def slit(u, v):
        a = (u * 2 - 1) * .92
        return (.1235 * math.sin(a), -.1445 * math.cos(a) - .029 * max(0, 1 - abs(a) * 2.4), 1.739 - v * .028)
    f.plate(slit, "void", "Head", nu=16, nv=1, thick=.003, inner=(0, .05, 1.72))
    def visor(u, v):
        a = (u * 2 - 1) * 1.25; k = 1 - abs(u * 2 - 1)
        z = 1.708 - v * (.150 - .030 * (1 - k))
        r = 1.05 + .02 * math.sin(v * 3.1)
        return (.121 * r * math.sin(a), -(.143 * r * math.cos(a)) - .036 * max(0, 1 - abs(a) * 2.4) * (1 - v * .4), z)
    f.plate(visor, "darksteel", "Head", nu=20, nv=6, rim="gold", edges="tb", rim_r=.0055, etch="b", band=.026, inner=(0, .05, 1.64))
    for s, _ in sides():
        f.box((0, 0, 0), (.040, .010, .012), "glow", "Head", bevel=0)
        f.gear[-1].data.transform(Matrix.Translation((s * .046, -.139, 1.7255)) @ Matrix.Rotation(s * .42, 4, "Z") @ Matrix.Rotation(s * -.10, 4, "Y"))
        for i in range(3):
            f.box((s * (.034 + i * .021), -.160 + i * .0085, 1.633 - i * .002), (.0065, .03, .044 - i * .007), "void", "Head", bevel=0)
        # A heavy brow that sweeps back to the visor's hinge.
        f.tube([(s * .004, -.172, 1.752), (s * .05, -.150, 1.748), (s * .095, -.098, 1.752), (s * .122, -.03, 1.735), (s * .127, .0, 1.70)], [.013, .012, .011, .009, .008], "gold", "Head", seg=7)
        f.ball((s * .126, .004, 1.692), .027, "gold", "Head", scale=(.45, 1, 1), sub=2)
    comb = [(0, -.128, 1.80), (0, -.085, 1.872), (0, -.02, 1.918), (0, .05, 1.915), (0, .105, 1.862), (0, .13, 1.79)]
    f.tube(comb, [.008, .013, .015, .015, .013, .008], "gold", "Head", seg=6)
    # A mane that falls from the crown and down his back.
    for i in range(330):
        t = .42 + .58 * rnd.random() ** .8; k = t * (len(comb) - 1.001); j = int(k); q = Vector(comb[j]).lerp(Vector(comb[j + 1]), k % 1)
        way = (Vector(comb[j + 1]) - Vector(comb[j])).normalized(); out = (q - Vector((0, .02, 1.72))).normalized()
        side = rnd.gauss(0, .024); l = .52 + rnd.uniform(-.12, .10); lift = .020 + rnd.uniform(-.006, .010)
        p = [q + Vector((side * .5, 0, 0))]; v = (out * .55 + Vector((0, .75, 0))).normalized()
        for n in range(6):
            step = l / 6
            p.append(p[-1] + v * (step if n else lift)); v = (v + Vector((side * 1.8, .10, -.42 - .16 * n))).normalized()
        w = rnd.uniform(.0075, .0105)
        shade = rnd.choice(((1, 1, 1), (.82, .82, .82), (.66, .66, .66)))
        f.tube(p, [w * .7, w, w * 1.05, w, w * .8, w * .55, .0008], "plume", "Head", seg=4, smooth=80)
    # Neck: mail, then a flared gorget.
    f.loft([(1.44, 0, .02, .15, .14), (1.56, 0, .012, .098, .112)], "mail", "neck_01", seg=22)
    f.loft([(1.455, 0, .02, .155, .145), (1.485, 0, .02, .124, .130), (1.525, 0, .014, .112, .126), (1.545, 0, .014, .120, .134)], "steel", "neck_01", bevel=.005, seg=24, caps=False, thick=.006)
    f.loft([(1.542, 0, .014, .127, .141), (1.553, 0, .014, .127, .141)], "gold", "neck_01", bevel=.003, seg=24, caps=False, thick=.004)
    # Breastplate: a narrow waist, a proud keel and flutes that fan from it.
    prof = ([0, .25, .5, .72, .9, 1], [.128, .188, .212, .202, .176, .168], [.118, .150, .178, .166, .146, .140])
    def chest(u, v, off=0.0):
        a = u * math.tau; z = 1.478 - v * .372
        rx, ry = np.interp(v, prof[0], prof[1]) + off, np.interp(v, prof[0], prof[2]) + off
        front = (a + math.pi) % math.tau - math.pi
        fan = max(0, 1 - abs(front) / 1.35) * math.sin(min(1, v * 1.15) * math.pi)
        lift = .034 * max(0, 1 - abs(front) * 1.5) ** 1.5 * math.sin(min(1, v + .12) * math.pi) + .0095 * fan * math.cos(front * 11)
        ry *= 1 - .20 * max(0, -math.cos(a)) * v  # cut in behind, clear of the cape
        return (rx * math.sin(a), .018 - (ry + lift) * math.cos(a), z)
    f.plate(chest, "steel", "spine_03", nu=72, nv=16, closed=True, etch="t", band=.036, inner=(0, .02, 1.3))
    f.emblem(f.gear[-1], 0, 1.352, .078, -1)
    f.loft([(1.470, 0, .022, .146, .134), (1.488, 0, .022, .134, .126)], "gold", "spine_03", seg=26, bevel=.004)
    # A second plate rises to a point over the belly, edged in gold.
    def plack(u, v):
        a = (u * 2 - 1) * 1.45; peak = .52 + .30 * abs(u * 2 - 1) ** .8
        return chest((a / math.tau) % 1, peak + (1 - peak) * v, .011)
    f.plate(plack, "darksteel", "spine_03", nu=36, nv=6, rim="gold", edges="t", rim_r=.0065, etch="t", band=.030, inner=(0, .02, 1.2))
    for u in (.1, .22, .34, .66, .78, .9):
        q = Vector(plack(u, .16)); f.ball(q + (q - Vector((0, .02, q.z))).normalized() * .008, .0085, "gold", "spine_03", sub=1)
    # Mail skirt that follows the thighs, then faulds that step down over it.
    def hips(o):
        g = {n: o.vertex_groups.new(name=n) for n in ("pelvis", "thigh_l", "thigh_r")}
        for v in o.data.vertices:
            t = max(0, min(1, (.98 - v.co.z) / .26)) * .85; r = max(0, min(1, .5 + v.co.x / .12))
            g["pelvis"].add([v.index], 1 - t, "REPLACE"); g["thigh_l"].add([v.index], t * r, "REPLACE"); g["thigh_r"].add([v.index], t * (1 - r), "REPLACE")
    f.loft([(1.06, 0, .012, .172, .150), (.98, 0, .012, .190, .165), (.86, 0, .012, .208, .176), (.735, 0, .014, .222, .188)], "mail", seg=36, caps=False, thick=.006, weights=hips)
    for i, z in enumerate((1.095, 1.045, .995)):
        k = i * .015
        def lame(u, v, z=z, k=k):
            a = u * math.tau; front = (a + math.pi) % math.tau - math.pi
            rx, ry = .172 + k + .022 * v, .150 + k + .020 * v
            dip = .022 * max(0, 1 - abs(front) * 2) * v
            return (rx * math.sin(a), .014 - (ry + .014 * max(0, 1 - abs(front) * 3)) * math.cos(a), z + .022 - v * .072 - dip)
        f.plate(lame, "steel" if i % 2 == 0 else "darksteel", "spine_01" if i == 0 else "pelvis", nu=48, nv=4, closed=True, rim="gold" if i == 2 else None, rim_r=.0055, etch="b" if i == 2 else "", band=.030, inner=(0, .014, z))
        f.rivets([Vector(lame(u / 16, .22)) * 1.0 + (Vector(lame(u / 16, .22)) - Vector((0, .014, z))).normalized() * .009 for u in range(16)], .006, "gold", "spine_01" if i == 0 else "pelvis")
    f.loft([(1.082, 0, .012, .186, .166), (1.122, 0, .012, .184, .164)], "leather", "spine_01", seg=28, bevel=.006)
    for s, sd in sides():
        sh, el, ha = f.at("upperarm_" + sd), f.at("lowerarm_" + sd), f.at("hand_" + sd)
        upper, lower = "upperarm_" + sd, "lowerarm_" + sd
        # Mail sleeve under everything, so no joint ever shows a gap.
        f.loft([(s * .15, sh.y, sh.z, .082, .080), (s * .26, sh.y, sh.z, .070, .070), (s * .42, sh.y + .006, sh.z, .062, .062)], "mail", upper, axis="x", seg=18)
        f.ball((s * .462, el.y + .004, el.z), .058, "mail", lower)
        # The shoulder is a dome, not a pipe. It turns half as far as the arm.
        def half(o, sd=sd):
            for n, w in (("clavicle_" + sd, .5), ("upperarm_" + sd, .5)):
                o.vertex_groups.new(name=n).add(range(len(o.data.vertices)), w, "REPLACE")
        big = 1.24 if s > 0 else 1.14
        tilt = Matrix.Rotation(rad(s * 24), 3, "Y"); mid = Vector((s * .205, sh.y - .006, sh.z - .012))
        def dome(u, v, big=big, tilt=tilt, mid=mid):
            a = u * math.tau; t = .05 + v * 1.42
            flute = 1 + .030 * math.cos(a * 9) * math.sin(t) * v
            flare = 1 + .10 * max(0, v - .82) / .18
            r = Vector((.150 * math.sin(t) * math.cos(a), .138 * math.sin(t) * math.sin(a), .142 * math.cos(t))) * big * flute * flare
            return mid + tilt @ r
        f.plate(dome, "steel", nu=54, nv=16, closed=True, rim="gold", rim_r=.008, etch="b", band=.056, weights=half, inner=mid)
        f.gem(tuple(mid + tilt @ Vector((0, 0, .142 * big + .004))), .020, .030, "gold", seg=8)
        o = f.gear[-1]; o.vertex_groups.clear(); half(o)
        if s > 0:  # a tall guard on the shield side, where the blows land
            def guard(u, v):
                a = rad(-62 + u * 124); return Vector((.112 + .018 * v, sh.y - .004 + .150 * math.sin(a), sh.z + .06 + (.075 + .060 * math.cos(a)) * (1 - v)))
            f.plate(guard, "darksteel", nu=16, nv=4, rim="gold", edges="t", rim_r=.007, etch="t", band=.036, weights=half, inner=(.30, sh.y, sh.z))
        for i, (x, r) in enumerate(((.285, .100), (.335, .088), (.380, .078))):
            f.loft([(s * (x - .035), sh.y - .004, sh.z, r * .90, r * .90), (s * (x + .030), sh.y - .004, sh.z, r, r)], "darksteel" if i % 2 == 0 else "steel", upper, axis="x", seg=22, thick=.007, caps=False, bevel=.003)
        # Elbow cop with a fan on the outside of the joint.
        f.ball((s * .464, el.y + .010, el.z), .070, "steel", lower, scale=(.85, 1.02, 1.0), sub=3)
        fan = [(.0, -.05)] + [(.066 * math.sin(t) * (1 + .10 * (j % 2)), .010 + .066 * math.cos(t) * (1 + .10 * (j % 2))) for j, t in enumerate([rad(-80 + q * 20) for q in range(9)])]
        f.prism(fan, .012, "gold", lower, M=Matrix.Translation((s * .468, el.y + .004, el.z + .060)) @ Matrix.Rotation(rad(90), 4, "X"), bevel=.003)
        # Vambrace, swelling to the forearm, and a bell cuff.
        f.shell([(s * .500, el.y - .002, el.z, .060, .060), (s * .555, el.y - .008, el.z, .070, .070), (s * .625, el.y - .016, el.z, .064, .064), (s * .685, el.y - .024, el.z, .053, .053), (s * .712, el.y - .027, el.z, .060, .059), (s * .755, el.y - .032, el.z, .088, .085)], "steel", lower, axis="x", nv=18, etch="b", band=.030)
        for x, r in ((.600, .070), (.668, .060)):  # straps that close it on the inside of the arm
            f.loft([(s * (x - .009), el.y - .014, el.z, r, r), (s * (x + .009), el.y - .016, el.z, r, r)], "darkleather", lower, axis="x", seg=22, thick=.005, caps=False)
            f.box((s * x, el.y - .015 - r - .004, el.z), (.026, .008, .022), "gold", lower, bevel=.002)
        for x, r in ((.755, .092), (.507, .064)):
            f.loft([(s * (x - .006), el.y - (.032 if x > .6 else .002), el.z, r, r * .97), (s * (x + .006), el.y - (.032 if x > .6 else .002), el.z, r, r * .97)], "gold", lower, axis="x", seg=24, thick=.004, caps=False)
        for i in range(3):
            f.box((s * (.768 + i * .026), ha.y - .012, ha.z + .026 - i * .003), (.030, .098 - i * .006, .020), "steel" if i % 2 else "darksteel", "hand_" + sd, bevel=.007)
        # Every finger is armoured joint by joint, with a spur on the knuckle.
        for j, name in enumerate(("index", "middle", "ring", "pinky", "thumb")):
            for i in range(1, 4):
                bone = f"{name}_0{i}_{sd}"; a, b = f.at(bone), f.at(f"{name}_0{i + 1}_{sd}" if i < 3 else f"{name}_04_leaf_{sd}")
                r = (.0162 if name == "thumb" else .0150 if j < 3 else .0135) - .0011 * i
                go = (b - a).normalized(); a = a - go * .004; b = b + go * (.007 if i < 3 else .016)
                f.tube([a, a.lerp(b, .25), a.lerp(b, .75), b], [r * 1.10, r * 1.12, r * .98, r * (.98 if i < 3 else .45)], "darksteel" if i % 2 else "steel", bone, seg=9)
            if name != "thumb":
                q = f.at(f"{name}_01_{sd}")
                f.gem((q.x, q.y, q.z + .016), .012, .020, "gold", f"{name}_01_{sd}", seg=6)
        # Tasset: a pointed plate that hangs on the front of the thigh.
        def tasset(u, v, s=s):
            k = u * 2 - 1; a = k * 1.15 * (1 - .55 * v ** 3)
            z = .985 - v * (.315 - .055 * abs(k))
            return (s * .108 + .134 * math.sin(a) + s * .012 * v, .010 - (.146 + .010 * v) * math.cos(a) - .018 * max(0, 1 - abs(k) * 3), z)
        f.plate(tasset, "steel", "thigh_" + sd, nu=22, nv=16, rim="gold", edges="lrb", rim_r=.006, etch="lrb", band=.030, inner=(s * .108, .05, .85))
        # Leg harness over dark cloth: cuisse, winged knee, shaped greave.
        f.shell([(.76, s * .102, .008, .106, .116, .010), (.70, s * .100, .010, .104, .114, .016), (.62, s * .098, .014, .094, .106, .018), (.545, s * .097, .020, .080, .092, .012)], "darksteel", "thigh_" + sd, nv=10, etch="b", band=.030, rim="gold", rim_r=.005)
        f.ball((s * .092, -.042, .498), .076, "steel", "calf_" + sd, scale=(1, .92, 1.10), sub=3)
        f.prism([(-.014, .070), (.014, .070), (.028, .01), (0, -.075), (-.028, .01)], .022, "gold", "calf_" + sd, M=Matrix.Translation((s * .092, -.114, .505)), bevel=.006)
        wing = [(-.02, -.035)] + [(.058 * math.sin(t) * (1 + .12 * (j % 2)), .058 * math.cos(t) * (1 + .12 * (j % 2))) for j, t in enumerate([rad(-20 + q * 22) for q in range(8)])]
        f.prism(wing, .014, "gold", "calf_" + sd, M=Matrix.Translation((s * .168, -.015, .50)) @ Matrix.Rotation(rad(90), 4, "Z"), bevel=.003)
        f.shell([(.450, s * .094, .054, .092, .110, .018), (.405, s * .094, .060, .086, .104, .022), (.335, s * .093, .068, .088, .106, .028), (.25, s * .090, .066, .076, .092, .026), (.16, s * .089, .060, .058, .070, .018), (.105, s * .089, .056, .052, .062, .012)], "steel", "calf_" + sd, nu=36, nv=20, etch="t", band=.040)
        for z, rx, ry in ((.355, .089, .107), (.215, .070, .084)):
            f.loft([(z - .010, s * .092, .072, rx, ry), (z + .010, s * .092, .072, rx + .001, ry + .001)], "darkleather", "calf_" + sd, seg=26, thick=.005, caps=False)
            f.box((s * (.092 + rx + .004), .072, z), (.008, .030, .026), "gold", "calf_" + sd, bevel=.002)
        for z, r in ((.450, 1.0), (.112, .60)):
            f.loft([(z - .008, s * .092, .055, .099 * r, .117 * r, .016), (z + .008, s * .092, .055, .099 * r, .117 * r, .016)], "gold", "calf_" + sd, seg=28, thick=.004, caps=False)
        # Sabaton: overlapping lames down to a point.
        x = s * .088
        f.loft([(.105, x, .052, .046, .046), (.06, x, .050, .050, .050), (-.03, x, .054, .054, .052)], "darksteel", "foot_" + sd, axis="y", seg=18, bevel=.005)
        for i, (y0, y1, r0, r1, h0, h1, bone) in enumerate(((.02, -.055, .058, .062, .064, .058, "foot_"), (-.04, -.105, .062, .060, .056, .047, "ball_"), (-.09, -.150, .059, .047, .046, .036, "ball_"), (-.135, -.225, .046, .010, .035, .016, "ball_"))):
            f.loft([(y0, x, h0 * .86, r0, h0), (y1, x, h1 * .86, r1, h1)], "steel" if i % 2 == 0 else "darksteel", bone + sd, axis="y", seg=18, bevel=.004)
    # Cloth in team colours: a tabard before and behind, and a great cape.
    tab = f.sheet([((-.075, -.205, 1.10), (-.085, -.250, .86), (-.098, -.225, .40)), ((.075, -.205, 1.10), (.085, -.250, .86), (.098, -.225, .40))], "team", "tabf", "pelvis", links=3, rows=18, folds=.010, across=14, etch="lrb", band=.034)
    f.emblem(tab, 0, .86, .056, -1)
    f.sheet([((-.10, .192, 1.06), (-.12, .215, .80), (-.13, .215, .5)), ((.10, .192, 1.06), (.12, .215, .80), (.13, .215, .5))], "team", "tabb", "pelvis", links=3, rows=14, folds=.012, across=10, etch="lrb", band=.040)
    cape = cloak(f, .39, 1.475, .15, .205, .20, n=5, etch="lr", band=.060, across=9, rows=26, folds=.034, hem=.15, trim=None)
    f.emblem(cape, 0, 1.04, .185)
    # A wolf's pelt over the shoulders: soft against all that steel.
    f.loft([(1.40, 0, .075, .205, .160), (1.455, 0, .06, .195, .155), (1.505, 0, .045, .150, .135)], "fur", "spine_03", seg=26, thick=.012, caps=False, arc=(-25, 205))
    for i in range(620):
        k = rnd.random(); a = rad(rnd.uniform(-38, 218)); d = Vector((math.cos(a), math.sin(a), 0))
        rx, ry, z = np.interp(k, [0, .5, 1], [.208, .188, .140]), np.interp(k, [0, .5, 1], [.168, .152, .126]), 1.392 + .120 * k
        q = Vector((rx * d.x, .055 + ry * d.y, z)); l = (.135 - .055 * k) * rnd.uniform(.75, 1.15); lean = Vector((-d.y, d.x, 0)) * rnd.uniform(-.030, .030)
        puff = rnd.uniform(.020, .040); w = rnd.uniform(.0065, .011)
        f.tube([q - d * .012 + Vector((0, 0, .008)), q + d * puff + Vector((0, 0, -l * .15)) + lean * .2, q + d * (puff + .012) + Vector((0, 0, -l * .55)) + lean * .6, q + d * puff * .8 + Vector((0, 0, -l)) + lean],
               [w * .8, w, w * .75, .0008], "fur", "spine_03", seg=4, smooth=80, color=((.30, .26, .21), (.20, .17, .14), (.42, .37, .30), (.55, .50, .42))[min(3, int(abs(rnd.gauss(0, 1.4))))])
    for s, sd in sides():
        f.ball((s * .135, -.112, 1.468), .032, "gold", "spine_03", scale=(1, .6, 1), sub=2)
        f.tube([(s * .135, -.118, 1.468), (s * .07, -.168, 1.447), (0, -.186, 1.438)], .0075, "gold", "spine_03", seg=6)

    # Iron spikes from a portcullis, bolted to the shoulder he leads with.
    sh = f.at("upperarm_l")
    for i, (x, l) in enumerate(((.155, .150), (.215, .190), (.275, .150))):
        root = Vector((x, sh.y + .012, sh.z + .130 - abs(x - .215) * .4)); way = Vector(((x - .17) * 1.6, .18, 1)).normalized()
        n = len(f.gear)
        f.tube([root - way * .05, root + way * l * .55, root + way * l * .62, root + way * l], [.021, .019, .028, .002], "darksteel", seg=6, smooth=20)
        f.gear[n].vertex_groups.clear()
        for g, w in (("clavicle_l", .5), ("upperarm_l", .5)):
            f.gear[n].vertex_groups.new(name=g).add(range(len(f.gear[n].data.vertices)), w, "REPLACE")

    def plank():
        # Hammered from the plank: a thick heart, two ground edges, a blunt nose.
        rows = [(.13, .108), (.20, .150), (.34, .158), (.55, .152), (.80, .154), (1.05, .150), (1.30, .154), (1.50, .152), (1.62, .140), (1.74, .062)]
        zs = [rows[0][0] + (rows[-1][0] - rows[0][0]) * i / 40 for i in range(41)]
        bites = {9: .020, 17: .012, 18: .026, 27: .014, 33: .022}
        me = bpy.data.meshes.new("plank"); bm = bmesh.new(); rings = []
        for i, z in enumerate(zs):
            w = float(np.interp(z, *zip(*rows))); t = .030 if i < 38 else .030 - (i - 37) * .008
            l, r = w - bites.get(i, 0) - rnd.uniform(0, .003), w - bites.get(i + 11, 0) - rnd.uniform(0, .003)
            c = w - .045
            rings.append([bm.verts.new(v) for v in ((-l, 0, z), (-c, -t, z), (c, -t, z), (r, 0, z), (c, t, z), (-c, t, z))])
        for a, b in zip(rings, rings[1:]):
            for i in range(6):
                q = bm.faces.new((a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i])); q.material_index = 0 if i in (1, 4) else 1
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        q = f.add(me, "darksteel", smooth=20, color=(.215, .22, .245)); q.data.materials.append(material("steel", (.66, .68, .72)))
        # The door's boards still show, and every debt it closed is cut into it.
        for s in (1, -1):
            for x in (-.052, .052): f.box((x, s * .031, .90), (.007, .006, 1.42), "darksteel", bevel=.002)
            for i in range(13):
                if i % 5 == 4:
                    f.prism([(-.036, .70 + i * .026 - .10), (-.030, .70 + i * .026 - .106), (.036, .70 + i * .026 - .010), (.030, .70 + i * .026 - .002)], .004, "steel", M=Matrix.Translation((0, s * .031, 0)), color=(.62, .64, .68), bevel=0)
                else:
                    f.box((rnd.uniform(-.003, .003), s * .031, .70 + i * .026), (.060, .004, .0075), "steel", color=(.62, .64, .68), bevel=0)
        # Two hinge straps with their bolts, still on it.
        for z, h in ((.50, .050), (1.18, .046)):
            for s in (1, -1):
                f.prism([(-.118, z - h * .5), (.050, z - h * .5), (.100, z - h * .16), (.118, z), (.100, z + h * .16), (.050, z + h * .5), (-.118, z + h * .5)], .012, "gold", M=Matrix.Translation((0, s * .034, 0)), bevel=.003)
                for x in (-.092, -.030, .032): f.ball((x, s * .041, z), .0115, "steel", scale=(1, .7, 1), sub=1)
        # The keyhole, right way up when the blade stands in the ground. Something still shines through from the other side.
        for s in (1, -1):
            for mat, k, y in (("gold", 1.32, .0305), ("glow", 1.0, .0335)):
                hole = [(.030 * k * math.sin(t), .285 - .030 * k * math.cos(t)) for t in [rad(-145 + i * 290 / 14) for i in range(15)]] + [(.030 * k, .285 + .092 * k), (-.030 * k, .285 + .092 * k)]
                f.prism(hole, .008, mat, M=Matrix.Translation((0, s * y, 0)), bevel=0)
        # Guard: the door's own bar, with the hinge pins for ends.
        f.box((0, 0, .118), (.34, .064, .046), "darksteel", bevel=.008)
        for s in (1, -1): f.tube([(s * .182, 0, .062), (s * .182, 0, .176)], .030, "gold", seg=12, smooth=40, bevel=.003)
        f.tube([(0, 0, -.40), (0, 0, .10)], .0195, "darkleather", seg=10)
        for i in range(13): f.tube([(.0215 * math.cos(t), .0215 * math.sin(t), -.385 + i * .036 + t * .0045) for t in [k * math.tau / 10 for k in range(11)]], .0048, "leather", seg=4)
        # Pommel: the door knocker.
        f.ball((0, 0, -.415), .034, "darksteel", sub=2)
        f.tube([(.052 * math.sin(t), 0, -.478 + .052 * math.cos(t)) for t in [k * math.tau / 20 for k in range(21)]], .0115, "gold", seg=8)
    at = fist(f, -1, "r")
    f.chain("blade", "hand_r", [at, at + Vector((0, 0, .1))])
    weapon(f, "Weapon", "blade_0", at, plank)
    return f


def ruinscribe():
    reset()
    arm, body = bring(OUTFIT + "Outfits/Female_Peasant.gltf")
    def ink(c):
        g = c.mean(1, keepdims=True); warm = (c[:, :1] - c[:, 2:3])
        out = np.where(warm > .13, np.concatenate([g * .34, g * .23, g * .50], 1), np.concatenate([g * .30, g * .22, g * .44], 1))
        return np.where(g < .16, c * .9, out)
    recolor("Peasant_BaseColor", ink)
    a2, head = bring(BODY + "Superhero_Female_FullBody.gltf")
    cut_head(head, 1.455)
    a3, hair = bring(HAIR + "Hair_Buns.gltf")
    # The base body stands a little lower than the outfit; line the necks up.
    f = Figure(arm, body, "ruinscribe")
    slim_legs(f, body, .72)
    d = f.at("Head") - (a2.matrix_world @ a2.data.bones["Head"].head_local)
    for o in head + hair:
        o.parent = None
        o.data.transform(Matrix.Translation(d) @ o.matrix_world); o.matrix_world = Matrix()
        for m in list(o.modifiers): o.modifiers.remove(m)
        o.modifiers.new("Armature", "ARMATURE").object = arm
        if o in hair:
            o.vertex_groups.clear(); g = o.vertex_groups.new(name="Head"); g.add(range(len(o.data.vertices)), 1, "REPLACE")
    for a in (a2, a3):
        if a: bpy.data.objects.remove(a)
    f.meshes += head + hair
    coat_c, deep = (.215, .14, .33), (.14, .085, .22)
    # A long split coat in ink violet (scarlet would read as team Ruin), ivory panel in front, team stole over it.
    ring = []
    for i in range(9):
        a = rad(-62 + i * (360 - 56) / 8)  # open at the front
        ca, sa = math.cos(a), math.sin(a)
        ring.append(((.168 * ca, .04 + .152 * sa, 1.075), (.245 * ca, .045 + .235 * sa, .78), (.325 * ca, .06 + .32 * sa, .16)))
    coat = f.sheet(ring, "cloth", "skirt", "pelvis", links=4, rows=26, folds=.030, across=8, color=coat_c, hem=.008, etch="lrb", band=.070)
    # The coat is dipped in ink: it darkens all the way down to a hem of gold thread.
    coat["dip"] = (.20, .72, .30, .26, .40)
    f.sheet([((-.075, -.112, 1.075), (-.085, -.16, .74), (-.10, -.20, .26)), ((.075, -.112, 1.075), (.085, -.16, .74), (.10, -.20, .26))], "team", "stole", "pelvis", links=4, rows=20, folds=.01, across=12, etch="lrb", band=.040)
    for z in (.92, .80, .68):
        at = Matrix.Translation((0, -.17 - (.92 - z) * .13, z))
        f.prism([(0, .046), (.031, 0), (0, -.046), (-.031, 0)], .012, "gold", "stole0_1", M=at, bevel=.003)
        f.gem((0, -.180 - (.92 - z) * .13, z), .014, .026, "glow", "stole0_1", seg=4)
    f.loft([(1.055, 0, .03, .142, .128), (1.115, 0, .028, .134, .118)], "darkleather", "spine_01", seg=24, bevel=.008)
    seal(f, "spine_01", Matrix.Translation((0, -.104, 1.085)), .036)
    # Mantle: high collar, layered shoulders, open throat.
    f.shell([(1.475, 0, .075, .105, .10), (1.445, 0, .07, .15, .125), (1.39, 0, .065, .215, .175), (1.33, 0, .065, .228, .192)], "team", "spine_03", nu=44, nv=12, thick=.012, arc=(-62, 242), etch="blr", band=.044)
    f.loft([(1.318, 0, .065, .235, .198), (1.336, 0, .065, .235, .198)], "gold", "spine_03", seg=30, thick=.006, caps=False, arc=(-62, 242))
    f.shell([(1.565, 0, .094, .140, .118), (1.50, 0, .085, .112, .10), (1.43, 0, .08, .098, .092)], "cloth", "spine_03", nu=34, nv=10, thick=.01, arc=(-38, 218), color=deep, etch="t", band=.046)
    f.loft([(1.548, 0, .092, .136, .116), (1.562, 0, .092, .138, .118)], "gold", "spine_03", seg=24, thick=.006, caps=False, arc=(-38, 218))
    f.ball((0, -.085, 1.37), .026, "gold", "spine_03", scale=(1, .6, 1)); f.gem((0, -.102, 1.37), .014, .02, "glow", "spine_03")
    cape = cloak(f, .30, 1.39, .26, .19, .27, n=5, hem=.012, trim=None, etch="lrb", band=.066, across=8, rows=24, folds=.028)
    f.emblem(cape, 0, .98, .155)
    for s, sd in sides():
        sh, el, ha = f.at("upperarm_" + sd), f.at("lowerarm_" + sd), f.at("hand_" + sd)
        f.shell([(s * .15, sh.y, sh.z + .01, .088, .082), (s * .20, sh.y, sh.z + .008, .094, .088), (s * .265, sh.y, sh.z, .080, .078)], "team", "upperarm_" + sd, axis="x", thick=.01, etch="b", band=.036)
        f.loft([(s * .249, sh.y, sh.z, .083, .081), (s * .262, sh.y, sh.z, .083, .081)], "gold", "upperarm_" + sd, axis="x", seg=20, thick=.005, caps=False)
        # A slashed oversleeve, then the bell.
        f.shell([(s * .24, sh.y, sh.z, .070, .070), (s * .30, sh.y, sh.z, .076, .074), (s * .36, sh.y, sh.z, .068, .067), (s * .42, el.y, el.z, .056, .056)], "cloth", "upperarm_" + sd, axis="x", thick=.008, color=coat_c, etch="b", band=.034)
        wraps(f, "upperarm_" + sd, "x", (s * .315, sh.y, sh.z), (s * .345, sh.y, sh.z), 1, .079, .077, "gold", w=.006)
        f.shell([(s * .40, el.y - .003, el.z, .05, .05), (s * .50, el.y - .018, el.z - .012, .068, .066), (s * .585, el.y - .031, el.z - .038, .106, .084)], "cloth", "lowerarm_" + sd, axis="x", thick=.008, color=coat_c, etch="b", band=.046)
        f.loft([(s * .568, el.y - .03, el.z - .034, .102, .082), (s * .582, el.y - .031, el.z - .036, .103, .083)], "gold", "lowerarm_" + sd, axis="x", seg=20, thick=.005, caps=False)
    # The unfinished Pact on her hip, chained shut.
    n = len(f.gear)
    f.box((0, 0, 0), (.055, .15, .19), "page", "pelvis", bevel=.004)
    for x in (-.034, .034): f.box((x, 0, 0), (.012, .165, .205), "leather", "pelvis", bevel=.005)
    f.box((0, .08, 0), (.078, .012, .205), "leather", "pelvis", bevel=.005)
    f.box((.042, 0, 0), (.006, .03, .21), "gold", "pelvis", bevel=.002)
    for z in (-.09, .09):
        for y in (-.072, .072): f.box((.040, y, z), (.008, .026, .026), "gold", "pelvis", bevel=.003)
    for o in f.gear[n:]: o.data.transform(Matrix.Translation((.225, .03, .93)) @ Matrix.Rotation(rad(12), 4, "Y"))

    # Rolled scrolls and an ink bottle on the other hip.
    for i, (y, h) in enumerate(((-.02, .17), (.035, .21), (.085, .15))):
        f.tube([(-.205, y, .98 - h * .6), (-.212, y, .98 + h * .4)], .018, "bone", "pelvis", seg=10); f.loft([(.965, -.2115, y, .024, .024), (.985, -.2115, y, .024, .024)], "leather", "pelvis", seg=10)
    f.loft([(.90, -.165, -.115, .024, .024), (.945, -.165, -.115, .026, .026), (.96, -.165, -.115, .011, .011), (.975, -.165, -.115, .013, .013)], "gold", "pelvis", seg=10)

    def staff():
        f.tube([(0, 0, -.72), (.006, 0, -.3), (-.005, .004, .1), (.004, 0, .5), (0, 0, .82)], [.013, .016, .017, .017, .02], "wood", seg=9)
        f.tube([(0, 0, -.07), (0, 0, .09)], .021, "leather", seg=9)
        f.loft([(-.76, 0, 0, .004, .004), (-.70, 0, 0, .018, .018), (-.67, 0, 0, .021, .021)], "gold", seg=9)
        f.loft([(.76, 0, 0, .02, .02), (.80, 0, 0, .036, .036), (.835, 0, 0, .026, .026)], "gold", seg=12)
        f.tube([(.135 * math.cos(t), 0, 1.0 + .165 * math.sin(t)) for t in [rad(112 + i * 316 / 26) for i in range(27)]], [.008 + .013 * math.sin(i / 26 * math.pi) for i in range(27)], "gold", seg=7)
        f.gem((0, 0, .985), .046, .105, "glow")
        for s in (1, -1):
            f.tube([(s * .02, 0, .83), (s * .05, 0, .87), (s * .035, 0, .92)], [.009, .007, .003], "gold", seg=6)
    weapon(f, "Weapon", "hand_r", fist(f, -1, "r"), staff)
    return f


def lanternkeeper():
    reset()
    arm, body = bring(OUTFIT + "Outfits/Male_Peasant.gltf")
    def wool(c):
        g = c.mean(1, keepdims=True)
        return (.26 + g * .7).clip(0, .6) * np.array([[1.0, .89, .70]])
    recolor("Peasant_BaseColor", wool)
    f = Figure(arm, body, "lanternkeeper")
    slim_legs(f, body, .66)
    f.boots = (.5, .42, .30, .24)
    robe, dark, grey = (.44, .38, .285), (.23, .185, .145), (.58, .55, .50)
    H = f.at("Head")
    # A pilgrim's hat: a wide brim and a bent crown. It is the shape you know him by.
    f.ball((0, H.y - .03, 1.635), .10, "void", "Head", scale=(.92, .98, 1.15), sub=3)
    # Grey hair falls from under the hat to the collar.
    locks = random.Random(3)
    for i in range(21):
        a = rad(-8 + i * 196 / 20); ca, sa = math.cos(a), math.sin(a); d = locks.uniform(-.02, .02)
        f.tube([(.090 * ca, H.y - .03 + .092 * sa, 1.74), (.108 * ca, H.y - .02 + .112 * sa, 1.66), (.118 * ca, H.y + .124 * sa, 1.56 + d), (.112 * ca, H.y + .02 + .13 * sa, 1.48 + d)], [.020, .024, .021, .004], "cloth", "Head", seg=6, smooth=80, color=(.62, .60, .56))
    for s, _ in sides(): almond(f, s, (s * .040, H.y - .126, 1.668), .027, .010, 2)
    f.loft([(1.735, 0, .0, .315, .325), (1.722, 0, -.002, .30, .31), (1.748, 0, .0, .20, .21), (1.768, 0, .0, .128, .142)], "cloth", "Head", seg=30, thick=.012, caps=False, color=dark, bevel=.003)
    f.loft([(1.728, 0, 0, .318, .328), (1.742, 0, 0, .318, .328)], "gold", "Head", seg=30, thick=.006, caps=False)
    f.loft([(1.752, 0, 0, .132, .146), (1.82, 0, .006, .122, .134), (1.865, 0, .016, .112, .12), (1.895, 0, .038, .088, .092), (1.90, 0, .062, .052, .056), (1.895, 0, .075, .004, .004)], "cloth", "Head", seg=22, color=dark)
    f.loft([(1.765, 0, 0, .136, .150), (1.805, 0, .003, .128, .142)], "team", "Head", seg=24, thick=.006, caps=False)
    # Three candles burn on the brim: he is his own lantern.
    for a, h in ((205, .085), (232, .060), (182, .050)):
        x, y = .185 * math.cos(rad(a)), .195 * math.sin(rad(a)); z = 1.752
        f.loft([(z - .012, x, y, .027, .027), (z, x, y, .024, .024), (z + .012, x, y, .0165, .0165), (z + h, x, y, .0145, .0145), (z + h + .003, x, y, .009, .009)], "ivory", "Head", seg=12, bevel=.002)
        for k in range(3): f.tube([(x + .014 * math.cos(k * 2.2 + a), y + .014 * math.sin(k * 2.2 + a), z + h), (x + .0165 * math.cos(k * 2.2 + a), y + .0165 * math.sin(k * 2.2 + a), z + h * (.45 + .15 * k))], [.004, .0045], "ivory", "Head", seg=5)
        f.loft([(z + h + .004, x, y, .002, .002), (z + h + .018, x, y, .0095, .0095), (z + h + .034, x, y, .0055, .0055), (z + h + .054, x, y, .0004, .0004)], "glow", "Head", seg=8)
    # Beard and moustache in locks that taper, long enough to break the robe.
    for row, (y, l, n) in enumerate(((.100, .34, 9), (.112, .29, 8), (.120, .21, 7))):
        for i in range(n):
            k = i / (n - 1) * 2 - 1; x = k * (.066 - row * .008); end = l * (1 - .45 * k * k) + locks.uniform(-.02, .02)
            f.tube([(x, H.y - y + .035 * k * k, 1.622), (x * 1.06, -.150 - row * .012 + .03 * k * k, 1.622 - end * .35), (x * .85, -.196 - row * .012 + .03 * k * k, 1.622 - end * .72), (x * .5, -.226 - row * .010 + .03 * k * k, 1.622 - end)], [.016, .020, .015, .002], "cloth", "Head", seg=6, smooth=80, color=(grey, (.50, .47, .43), (.66, .63, .58))[(i + row) % 3])
    for s, _ in sides():
        f.tube([(s * .004, H.y - .142, 1.630), (s * .036, H.y - .150, 1.622), (s * .066, H.y - .132, 1.588), (s * .078, H.y - .120, 1.545)], [.013, .015, .011, .002], "cloth", "Head", seg=6, smooth=80, color=(.66, .63, .58))
        f.tube([(s * .012, H.y - .128, 1.692), (s * .042, H.y - .130, 1.700), (s * .074, H.y - .100, 1.690)], [.008, .011, .004], "cloth", "Head", seg=6, smooth=80, color=(.66, .63, .58))
    # A long wool habit, closed in front, with a team scapular before and behind.
    ring = []
    for i in range(9):
        a = rad(78 + i * 384 / 8); ca, sa = math.cos(a), math.sin(a)
        ring.append(((.185 * ca, .035 + .168 * sa, 1.09), (.265 * ca, .04 + .25 * sa, .75), (.335 * ca, .045 + .325 * sa, .13)))
    cloth = [f.sheet(ring, "cloth", "skirt", "pelvis", links=4, rows=26, folds=.032, across=8, color=robe, hem=.008, etch="b", band=.075)]
    cloth.append(f.loft([(1.03, 0, .02, .178, .165), (1.14, 0, .015, .172, .152), (1.30, 0, .02, .205, .172), (1.42, 0, .03, .19, .152), (1.48, 0, .035, .13, .125)], "cloth", "spine_02", seg=24, thick=.01, caps=False, color=robe, weights=lambda o: _torso(o)))
    # The scapular is dyed into the habit, so it can never slip through it.
    for o in cloth:
        o.data.materials.append(material("team")); dye = len(o.data.materials) - 1
        for q in o.data.polygons:
            if o is cloth[0]:  # whole columns of the weave, so the edge runs straight
                k = [v % (27 * 65) % 65 for v in q.vertices]; mid = sum(k) / len(k)
                inside = abs(mid - 32) < 5 or (max(k) - min(k) < 8 and (abs(mid - 2) < 4 or mid > 61))
            else: inside = abs(q.center.x) < .060
            if inside and q.material_index == 0: q.material_index = dye
    cloth[0]["dip"] = (.10, .55, .50, .42, .36)
    f.emblem(cloth[0], 0, .56, .060, -1)
    for r, z in ((.196, 1.075), (.194, 1.045)): f.loft([(z - .012, 0, .02, r, r - .018), (z + .012, 0, .02, r, r - .018)], "rope", "spine_01", seg=22, bevel=.004)
    f.tube([(.10, -.185, 1.06), (.11, -.215, .92), (.105, -.225, .72)], [.011, .011, .014], "rope", "pelvis", seg=6)
    for z in (.86, .79): f.ball((.108, -.219, z), .019, "rope", "pelvis", sub=1)
    # Gold lines beside the scapular, a ring of keys and a prayer book at the belt.
    f.box((-.215, -.075, .935), (.050, .125, .165), "leather", "pelvis", bevel=.006); f.box((-.218, -.075, .935), (.034, .131, .150), "page", "pelvis", bevel=.002)
    f.box((-.243, -.075, .935), (.006, .030, .168), "gold", "pelvis", bevel=.002)
    f.tube([(.198 + .034 * math.cos(t), -.090 + .012 * math.sin(t), .965 + .034 * math.sin(t)) for t in [i / 14 * math.tau for i in range(15)]], .0045, "darksteel", "pelvis", seg=5)
    for i, l in enumerate((.12, .15, .10)):
        x, y = .185 + i * .015, -.095 - i * .006
        f.tube([(x, y, .935), (x + (i - 1) * .012, y, .935 - l)], .0055, "gold", "pelvis", seg=5); f.box((x + (i - 1) * .012 + .011, y, .945 - l), (.022, .007, .024), "gold", "pelvis", bevel=.001)
    # Short layered cape: broad shoulders, clear team colour from behind.
    f.shell([(1.345, 0, .05, .285, .205), (1.29, 0, .05, .315, .236), (1.20, 0, .045, .338, .272)], "cloth", "spine_03", nu=48, nv=10, thick=.012, color=dark, etch="b", band=.040)
    o = f.shell([(1.525, 0, .055, .13, .125), (1.50, 0, .055, .208, .178), (1.455, 0, .055, .272, .214), (1.38, 0, .05, .298, .236), (1.28, 0, .045, .322, .264)], "team", "spine_03", nu=48, nv=16, thick=.012, etch="b", band=.050)
    f.emblem(o, 0, 1.395, .070)
    f.loft([(1.272, 0, .045, .329, .271), (1.290, 0, .045, .327, .268)], "gold", "spine_03", seg=40, thick=.007, caps=False)
    f.loft([(1.455, 0, .05, .135, .13), (1.54, 0, .03, .128, .13), (1.60, 0, .02, .118, .125)], "cloth", "spine_03", seg=22, thick=.012, caps=False, color=dark)
    # Bedroll and spare candles on his back: he has walked a long way.
    n = len(f.gear)
    f.loft([(-.19, 0, 0, .062, .062), (.19, 0, 0, .062, .062)], "leather", "spine_02", seg=16, axis="x", bevel=.01)
    for x in (-.12, .12): f.loft([(x - .012, 0, 0, .067, .067), (x + .012, 0, 0, .067, .067)], "gold", "spine_02", seg=16, axis="x")
    for o in f.gear[n:]: o.data.transform(Matrix.Translation((0, .235, 1.10)))
    for i, (x, h) in enumerate(((-.225, .11), (-.20, .15), (-.235, .08))):
        f.tube([(x, .02 + i * .035, .93), (x, .02 + i * .035, .93 + h)], .015, "ivory", "pelvis", seg=8)
    for s, sd in sides():
        sh, el, ha = f.at("upperarm_" + sd), f.at("lowerarm_" + sd), f.at("hand_" + sd)
        f.loft([(s * .16, sh.y, sh.z - .012, .070, .060), (s * .22, sh.y, sh.z - .006, .078, .070), (s * .30, sh.y, sh.z - .002, .080, .076), (s * .44, el.y, el.z, .066, .064)], "cloth", "upperarm_" + sd, axis="x", seg=18, thick=.008, caps=False, color=robe)
        f.shell([(s * .43, el.y, el.z, .064, .062), (s * .55, el.y - .02, el.z - .02, .084, .078), (s * .66, el.y - .031, el.z - .047, .124, .098)], "cloth", "lowerarm_" + sd, axis="x", nv=14, thick=.009, color=robe, etch="b", band=.052)

    def crook():
        f.tube([(0, 0, -.74), (.008, 0, -.3), (-.006, .005, .1), (.005, 0, .5), (0, 0, .80)], [.015, .018, .019, .019, .021], "wood", seg=9)
        f.tube([(0, 0, -.07), (0, 0, .09)], .023, "leather", seg=9)
        f.loft([(-.78, 0, 0, .005, .005), (-.72, 0, 0, .021, .021), (-.68, 0, 0, .024, .024)], "gold", seg=9)
        f.loft([(.72, 0, 0, .024, .024), (.76, 0, 0, .034, .034), (.80, 0, 0, .025, .025)], "gold", seg=12)
        f.tube([(.17 * (1 - math.cos(t)), 0, .80 + .30 * math.sin(t * .93)) for t in [rad(i * 200 / 14) for i in range(15)]], [.021 - .011 * i / 14 for i in range(15)], "wood", seg=8)
        # The lantern: a gold cage round a flame, big enough to read across the field.
        x, z = .325, .60
        f.tube([(x, 0, .79), (x, 0, z + .15)], .006, "gold", seg=6)
        f.loft([(z + .155, x, 0, .008, .008), (z + .13, x, 0, .035, .035), (z + .085, x, 0, .10, .10), (z + .07, x, 0, .10, .10)], "gold", seg=6, smooth=1)
        f.loft([(z - .13, x, 0, .06, .06), (z - .11, x, 0, .092, .092), (z - .09, x, 0, .092, .092)], "gold", seg=6, smooth=1)
        for i in range(6):
            a = math.tau * i / 6
            f.tube([(x + .083 * math.cos(a), .083 * math.sin(a), z - .10), (x + .088 * math.cos(a), .088 * math.sin(a), z + .08)], .007, "gold", seg=5)
        f.loft([(z - .09, x, 0, .02, .02), (z - .04, x, 0, .058, .058), (z + .01, x, 0, .050, .050), (z + .07, x, 0, .006, .006)], "glow", seg=12)
    weapon(f, "Weapon", "hand_r", fist(f, -1, "r"), crook)
    return f


def thornwright():
    reset()
    arm, body = bring(OUTFIT + "Outfits/Female_Ranger.gltf")
    def bark(c):
        g = c.mean(1, keepdims=True)
        green = (c[:, 1:2] > c[:, :1] * 1.15) & (c[:, 1:2] > c[:, 2:3] * 1.15)
        return np.where(green, np.concatenate([g * .60, g * .80, g * .42], 1), c)
    recolor("Ranger_BaseColor", bark)
    f = Figure(arm, body, "thornwright")
    # Hood in shadow: a dark face with two lit eyes and a cloth mask.
    H = f.at("Head")
    f.ball((0, H.y - .035, 1.605), .098, "void", "Head", scale=(.9, .95, 1.2), sub=3)
    f.loft([(1.50, 0, H.y - .02, .072, .088), (1.56, 0, H.y - .034, .083, .10, .012), (1.60, 0, H.y - .034, .086, .102, .016)], "cloth", "Head", seg=20, color=(.24, .30, .15), bevel=.004)
    for s, sd in sides():
        f.prism([(-.02, .004), (.0, .011), (.02, .002), (.0, -.006)], .012, "glow", "Head", M=Matrix.Translation((s * .036, H.y - .137, 1.632)) @ Matrix.Rotation(rad(-9 * s), 4, "Y"))
    # A peak and a drop so the hood is no ball from behind.
    f.loft([(-.02, 0, 1.70, .05, .062), (.05, 0, 1.70, .04, .05), (.11, 0, 1.675, .022, .028), (.155, 0, 1.64, .004, .005)], "cloth", "Head", axis="y", seg=12, color=(.20, .30, .11)) if 0 else None
    # Half cloak in team colour over the left shoulder, leaving quiver and back clear.
    cape = f.sheet([((-.04, .165, 1.44), (-.05, .215, 1.0), (-.03, .25, .50)), ((.10, .17, 1.455), (.13, .23, 1.0), (.15, .28, .44)), ((.205, .11, 1.455), (.245, .18, 1.0), (.27, .23, .46)), ((.225, .02, 1.44), (.29, .09, 1.02), (.315, .15, .54))], "team", "cape", "spine_03", links=5, rows=24, folds=.026, across=8, hem=.03, etch="lrb", band=.056)
    f.emblem(cape, .13, .84, .125)
    f.shell([(1.49, .01, .08, .115, .11), (1.45, .015, .075, .165, .125), (1.395, .02, .07, .20, .135)], "team", "spine_03", nu=36, nv=10, thick=.014, etch="b", band=.044)
    f.ball((-.075, -.045, 1.445), .028, "gold", "spine_03", scale=(1, .6, 1)); f.gem((-.075, -.066, 1.445), .013, .019, "glow", "spine_03")
    # Quiver slung low behind the right hip: clear of the bow when she turns side on.
    n = len(f.gear)
    f.loft([(-.26, 0, 0, .05, .045), (-.235, 0, 0, .058, .052)], "darkleather", "pelvis", seg=20, bevel=.006)
    f.shell([(.23, 0, 0, .076, .068), (.20, 0, 0, .071, .063), (0, 0, 0, .066, .059), (-.25, 0, 0, .058, .052)], "leather", "pelvis", nu=24, nv=22, etch="tb", band=.060)
    for z in (-.18, .02, .19): f.loft([(z, 0, 0, .073, .066), (z + .022, 0, 0, .074, .067)], "gold", "pelvis", seg=16, thick=.003)
    f.loft([(.205, 0, 0, .072, .065), (.216, 0, 0, .072, .065)], "void", "pelvis", seg=20)
    rnd = random.Random(4)
    for i in range(7):
        a = i * 2.4; r = .036 * math.sqrt(i / 6); x, y = r * math.cos(a), r * math.sin(a); h = .36 + rnd.uniform(-.03, .04)
        f.tube([(x, y, .1), (x * 1.3, y * 1.3, h)], .005, "wood", "pelvis", seg=5)
        for k in range(3):
            f.prism([(.003, h - .115), (.026, h - .09), (.026, h - .025), (.003, h - .008)], .004, "team", "pelvis", M=Matrix.Translation((x * 1.3, y * 1.3, 0)) @ Matrix.Rotation(k * math.tau / 3 + a, 4, "Z"))
    for o in f.gear[n:]: o.data.transform(Matrix.Translation((-.10, .185, 1.00)) @ Matrix.Rotation(rad(-58), 4, "Y") @ Matrix.Rotation(rad(8), 4, "X"))
    # A crown of briar grows through the hood: her outline against any sky.
    for s, _ in sides():
        stem = [Vector((s * x, H.y + y, z)) for x, y, z in ((.050, -.030, 1.735), (.095, -.010, 1.815), (.150, .030, 1.875), (.165, .070, 1.950), (.140, .095, 2.010))]
        f.tube(stem, [.017, .015, .012, .008, .001], "wood", "Head", seg=7)
        for i, d in ((1, (.055, -.040, .035)), (2, (.065, .010, .010)), (2, (-.035, -.030, .070)), (3, (.050, .020, .035))):
            q = stem[i]; d = Vector((s * d[0], d[1], d[2])); f.tube([q, q + d * .6 + Vector((0, 0, -.006)), q + d], [.009, .007, .001], "wood", "Head", seg=5)
    # Leaves of dyed leather lie over the shoulders like shingles.
    leaf = [(0, .035), (.030, .012), (.036, -.030), (.022, -.075), (0, -.115), (-.022, -.075), (-.036, -.030), (-.030, .012)]
    for row, (rx, ry, z, k) in enumerate(((.222, .152, 1.402, 13), (.196, .140, 1.438, 12), (.160, .124, 1.470, 11))):
        for i in range(k):
            a = math.tau * (i + .5 * (row % 2)) / k; c, d = math.cos(a), math.sin(a)
            if d < -.80: continue
            M = Matrix.Translation((.012 + rx * c, .072 + ry * d, z)) @ Matrix.Rotation(a + rad(90), 4, "Z") @ Matrix.Rotation(rad(-34), 4, "X")
            f.prism(leaf, .010, "leather", "spine_03", M=M, bevel=.003, color=((.22, .33, .13), (.29, .40, .16), (.17, .26, .11))[(i + row) % 3])
    # Smaller ones climb the hood from the nape, each laid on the cloth below it.
    hood = [o for o in body if "Hood" in o.name][0]; W = hood.matrix_world.inverted()
    mid = Vector((0, H.y - .02, 1.62)); small = [(x * .92, z * .72) for x, z in leaf]
    for row, (up, k) in enumerate(((-14, 9), (6, 9), (26, 8), (46, 6), (66, 3))):
        for i in range(k):
            a = rad(-8 + 196 * (i + .5 * (row % 2) + .25) / k); e = rad(up)
            d = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
            hit, q, no, _ = hood.ray_cast(W @ (mid + d * .5), W.to_3x3() @ -d)
            if not hit: continue
            q = hood.matrix_world @ q; no = (hood.matrix_world.to_3x3() @ no).normalized()
            if no.dot(d) < 0: no = -no
            way = Vector((0, 0, 1)); way = (way - no * way.dot(no)).normalized(); side = way.cross(no).normalized() * -1
            M = Matrix((side, -no, way)).transposed().to_4x4(); M.translation = q + no * .008
            f.prism(small, .008, "leather", "Head", M=M @ Matrix.Rotation(rad(-11), 4, "X"), bevel=.002, color=((.17, .26, .11), (.22, .33, .13), (.29, .40, .16), (.22, .33, .13))[(i + row * 2) % 4])
    for s, sd in sides():
        # Thigh straps, a pouch, and a knee guard cut like a thorn leaf.
        th, calf = "thigh_" + sd, "calf_" + sd
        for z in (.70, .76) if s < 0 else (.73,):
            f.loft([(z - .013, s * .100, .008, .094, .104), (z + .013, s * .101, .007, .096, .106)], "darkleather", th, seg=22, thick=.007, caps=False, bevel=.003)
            f.box((s * .100, -.100, z), (.034, .012, .032), "gold", th, bevel=.003)
        if s < 0:
            f.box((-.205, .0, .735), (.045, .095, .115), "leather", th, bevel=.012); f.box((-.212, .0, .775), (.046, .102, .050), "darkleather", th, bevel=.010); f.ball((-.238, 0, .755), .010, "gold", th, sub=1)
        f.prism([(0, .105), (.030, .055), (.052, .02), (.036, -.035), (0, -.085), (-.036, -.035), (-.052, .02), (-.030, .055)], .020, "leather", calf, M=Matrix.Translation((s * .093, -.060, .500)) @ Matrix.Rotation(rad(-6), 4, "X"), bevel=.006, color=(.22, .33, .13))
        f.tube([(s * .093, -.074, .59), (s * .093, -.076, .50), (s * .093, -.062, .425)], [.004, .008, .003], "gold", calf, seg=5)
        # Bramble grows on her: thorns on shoulder and boots.
        sh = f.at("upperarm_" + sd)
        for i in range(3):
            f.tube([(s * (.16 + i * .035), sh.y + .005, sh.z + .055), (s * (.175 + i * .04), sh.y + .01, sh.z + .125 - i * .012)], [.012, .001], "bone", "upperarm_" + sd, seg=6) if s < 0 else None

    def bow():
        def limb(k):
            # Pale horn on dark wood, deep in the belly and long in the tip: from
            # behind her the bow is the one shape that says archer.
            pts = [(0, -.012, k * .05), (0, -.065, k * .22), (0, -.055, k * .43), (0, .035, k * .64), (0, .095, k * .76), (0, .075, k * .86)]
            f.tube(pts, [.030, .040, .034, .026, .018, .007], "wood", seg=8)
            f.tube([(0, y - r, z) for (_, y, z), r in zip(pts[1:], (.026, .022, .016, .010, .004))], [.022, .026, .022, .016, .005], "bone", seg=7)
            f.tube([(0, -.075, k * .16), (.030, -.066, k * .28), (0, -.036, k * .42), (-.026, -.010, k * .52), (0, .035, k * .62)], [.004, .010, .010, .008, .003], "moss", seg=5)
            for z, y in ((.26, -.09), (.42, -.075), (.55, -.03), (.66, .025)):
                f.tube([(0, y + .015, k * z), (0, y - .065, k * (z + .045))], [.014, .001], "bone", seg=5)
            f.gem((0, -.112, k * .20), .016, .030, "glow")
            f.loft([(k * .095, 0, -.03, .036, .038), (k * .135, 0, -.035, .037, .040)], "gold", seg=10)
        limb(1); limb(-1)
        f.tube([(0, -.012, -.06), (0, -.012, .06)], .021, "leather", seg=9)
    # Held in the left hand, limbs up and down when the arm points at a target.
    h = fist(f, 1, "l")
    weapon(f, "Weapon", "hand_l", h, bow, aim=(0, -1, 0), roll=rad(90))
    # Each limb bends on a bone of its own, more toward the tip.
    limbs = [f.chain("limb" + n, "hand_l", [h + Vector((0, k * .08, 0)), h + Vector((0, k * .46, 0))])[0] for n, k in (("u", -1), ("d", 1))]
    for o in f.gear:
        if o.get("part") != "Weapon": continue
        both = [o.vertex_groups.new(name=n) for n in limbs]; hold = o.vertex_groups["hand_l"]
        for v in o.data.vertices:
            d = v.co.y - h.y; w = max(0, min(1, (abs(d) - .08) / .58))
            both[0 if d < 0 else 1].add([v.index], w, "REPLACE"); hold.add([v.index], 1 - w, "REPLACE")
    # The string lives on its own bone so a draw can bend it.
    top, bot = Vector((h.x - .06, h.y - .83, h.z)), Vector((h.x - .06, h.y + .83, h.z))
    mid = (top + bot) / 2
    nm = f.chain("string", "hand_l", [mid, mid + Vector((-.08, 0, 0))])[0]
    o = f.tube([top, top.lerp(mid, .5), mid, bot.lerp(mid, .5), bot], .0055, "string", seg=5)
    o["part"] = "Weapon"
    gs, ends = o.vertex_groups.new(name=nm), [o.vertex_groups.new(name=n) for n in limbs]
    for v in o.data.vertices:
        d = v.co.y - mid.y; w = max(0, 1 - abs(d) / .83); gs.add([v.index], w, "REPLACE"); ends[0 if d < 0 else 1].add([v.index], 1 - w, "REPLACE")
    n = len(f.gear)
    f.tube([(0, 0, 0), (0, 0, .74)], .0055, "wood", nm, seg=6)
    f.loft([(.72, 0, 0, .014, .006), (.735, 0, 0, .016, .006), (.80, 0, 0, .001, .001)], "steel", nm, seg=4)
    for k in range(3): f.prism([(.004, .02), (.028, .035), (.028, .12), (.004, .15)], .004, "team", nm, M=Matrix.Rotation(k * math.tau / 3, 4, "Z"))
    for o in f.gear[n:]:
        o.data.transform(Matrix.Translation(mid) @ Vector((1, 0, 0)).to_track_quat("Z", "Y").to_matrix().to_4x4()); o["part"] = "Arrow"
    return f


def ashrunner():
    reset()
    arm, body = bring(OUTFIT + "Outfits/Female_Peasant.gltf")
    def soot(c):
        g = c.mean(1, keepdims=True)
        return (.07 + g * .42).clip(0, .4) * np.array([[1.0, .97, .98]])
    recolor("Peasant_BaseColor", soot)
    f = Figure(arm, body, "ashrunner")
    slim_legs(f, body, .9)
    ash, coal, hide = (.33, .335, .36), (.20, .19, .215), (.27, .165, .115)
    H = f.at("Head")
    # A close cowl swept back to a point, and a pale mask with two lit slits.
    f.ball((0, H.y - .035, 1.635), .092, "void", "Head", scale=(.9, .90, 1.15), sub=3)
    f.shell([(1.808, 0, .040, .010, .012), (1.795, 0, .034, .046, .056), (1.765, 0, .024, .082, .100), (1.715, 0, .008, .106, .128), (1.65, 0, -.006, .113, .130), (1.58, 0, -.010, .103, .110), (1.52, 0, .000, .108, .110), (1.46, 0, .02, .150, .146)], "cloth", "Head", nu=44, nv=22, arc=(-52, 232), thick=.012, color=coal, etch="lr", band=.030)
    # A rolled edge round the face and three folds that run back to the point.
    f.tube([(s * x, y, z) for s, x, y, z in ((-1, .068, -.090, 1.52), (-1, .078, -.108, 1.60), (-1, .078, -.112, 1.68), (-1, .060, -.098, 1.755), (-1, .030, -.070, 1.795), (1, 0, -.058, 1.806), (1, .030, -.070, 1.795), (1, .060, -.098, 1.755), (1, .078, -.112, 1.68), (1, .078, -.108, 1.60), (1, .068, -.090, 1.52))], .0125, "cloth", "Head", seg=7, color=(.23, .22, .245), smooth=80)
    for s, x in ((1, .055), (-1, .055), (1, 0)):
        f.tube([(s * x * .7, -.055, 1.80 - x * .3), (s * x * 1.5, .03, 1.775 - x * .5), (s * x, .12, 1.765 - x * .4), (0, .21, 1.71)], [.006, .013, .012, .004], "cloth", "Head", seg=6, color=coal, smooth=80)
    f.tube([(0, .05, 1.755), (0, .14, 1.755), (0, .22, 1.70), (0, .27, 1.62)], [.07, .05, .028, .003], "cloth", "Head", seg=10, color=coal)
    f.loft([(1.535, 0, -.03, .030, .092), (1.58, 0, -.03, .062, .100), (1.64, 0, -.028, .080, .104), (1.70, 0, -.024, .080, .106), (1.745, 0, -.016, .066, .100), (1.785, 0, .004, .040, .080)], "bone", "Head", seg=20, arc=(200, 340), thick=.01, caps=False, bevel=.003)
    for s, _ in sides():
        f.prism([(-.028, .009), (.012, .006), (.026, -.007), (-.010, -.006)] if s < 0 else [(-.026, -.007), (-.012, .006), (.028, .009), (.010, -.006)], .012, "glow", "Head", M=Matrix.Translation((s * .036, -.135, 1.672)))
        f.prism([(-.006, .03), (.006, .03), (.0, -.05)], .008, "team", "Head", M=Matrix.Translation((s * .038, -.132, 1.625)))
    # Wrapped scarf with two long tails: the streamers you see when she runs.
    f.loft([(1.40, 0, .03, .150, .135), (1.45, 0, .025, .162, .148), (1.50, 0, .02, .135, .135), (1.545, 0, .015, .112, .120)], "team", "spine_03", seg=26, thick=.014, caps=False, bevel=.006)
    f.loft([(1.435, .01, .02, .166, .152), (1.475, -.01, .02, .155, .146)], "team", "spine_03", seg=26, thick=.018, caps=False, bevel=.008)
    for s, _ in sides():
        f.sheet([((s * .02, .165, 1.47), (s * .05, .29, 1.12), (s * .07, .38, .62)), ((s * .085, .155, 1.47), (s * .14, .28, 1.12), (s * .20, .36, .52))], "team", "cape", "spine_03", links=5, rows=24, folds=.018, across=10, hem=.03, etch="lrb", band=.036)
    # Fitted jerkin, crossed straps, a row of throwing knives.
    jerkin = f.shell([(1.44, 0, .025, .145, .125), (1.38, 0, .015, .172, .145), (1.27, 0, .006, .165, .148), (1.14, 0, .008, .138, .122), (1.06, 0, .012, .142, .125)], "leather", "spine_02", color=hide, nu=44, nv=20, thick=.01, weights=lambda o: _torso(o))
    f.emblem(jerkin, 0, 1.29, .092)
    # Studded strips over the hips and a stitched panel down the chest.
    for i in range(12):
        a = math.tau * (i + .5) / 12; c, d = math.sin(a), -math.cos(a); front = max(0, -d)
        M = Matrix.Translation((.160 * c, .012 + .145 * d, 1.05)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(rad(-9), 4, "X")
        bone = "thigh_l" if c > .5 else "thigh_r" if c < -.5 else "pelvis"
        l = .15 - .03 * front
        f.prism([(-.034, 0), (.034, 0), (.036, -l), (0, -l - .028), (-.036, -l)], .012, "darkleather" if i % 2 else "leather", bone, M=M, bevel=.003)
        for z in (.05, l - .01): f.ball(M @ Vector((0, -.009, -z)), .0075, "gold", bone, sub=1)
    for s, _ in sides():
        f.tube([(s * .070, -.118, 1.415), (s * .082, -.146, 1.33), (s * .070, -.140, 1.22), (s * .058, -.120, 1.12)], .0055, "bone", "spine_02", seg=5, weights=lambda o: _torso(o))
    for z in (1.07, 1.10): f.loft([(z - .014, 0, .012, .152, .136), (z + .014, 0, .012, .151, .135)], "darkleather", "spine_01", seg=24, bevel=.005)
    seal(f, "spine_01", Matrix.Translation((0, -.132, 1.085)), .034)
    f.tube([(-.13, .09, 1.42), (-.10, -.10, 1.36), (.02, -.155, 1.25), (.13, -.06, 1.13), (.10, .10, 1.10)], .013, "darkleather", "spine_02", seg=6)
    for i in range(4):
        p = Vector((-.085, -.125, 1.345)).lerp(Vector((.06, -.158, 1.215)), i / 3)
        f.prism([(-.010, .045), (.010, .045), (.012, -.02), (0, -.06), (-.012, -.02)], .010, "steel", "spine_03", M=Matrix.Translation(p + Vector((0, -.016, 0))) @ Matrix.Rotation(rad(-20), 4, "Y"), bevel=.002)
    # Split coat tails, short enough to keep the legs clear.
    for s, _ in sides():
        f.sheet([((s * .05, .135, 1.07), (s * .07, .20, .86), (s * .08, .25, .60)), ((s * .13, .08, 1.07), (s * .19, .12, .86), (s * .24, .15, .62)), ((s * .148, -.02, 1.07), (s * .215, -.02, .88), (s * .25, -.03, .70))], "cloth", "skirt", "pelvis", links=3, rows=18, folds=.016, across=8, color=ash, hem=.02, etch="lrb", band=.044)
    for s, sd in sides():
        sh, el, ha = f.at("upperarm_" + sd), f.at("lowerarm_" + sd), f.at("hand_" + sd)
        # One armoured shoulder only; the other arm is wrapped cloth.
        if s > 0:
            for x, r in ((.10, .086), (.05, .096), (.0, .104)):
                f.shell([(s * (.145 + x), sh.y, sh.z + .012, r * .62, r * .62), (s * (.185 + x), sh.y, sh.z + .012, r * .90, r * .88), (s * (.232 + x), sh.y, sh.z + .010, r, r * .96)], "darksteel", "upperarm_" + sd, axis="x", thick=.008, etch="b", band=.030, rim="gold", rim_r=.004)
        else:
            f.loft([(s * .17, sh.y, sh.z + .006, .078, .074), (s * .30, sh.y, sh.z, .064, .062)], "cloth", "upperarm_" + sd, axis="x", seg=18, thick=.008, caps=False, color=ash)
        for i in range(4):
            x = .50 + i * .048
            f.loft([(s * x, el.y - .004 - i * .006, el.z, .052 - i * .002, .050 - i * .002), (s * (x + .040), el.y - .008 - i * .006, el.z, .055 - i * .002, .053 - i * .002)], "leather", "lowerarm_" + sd, color=hide if i % 2 else coal, axis="x", seg=16, thick=.006, caps=False)
        greave(f, s, sd, "leather", "darksteel", "gold", color=hide)
        # Plate on the leading thigh, strips of ash cloth round the other.
        if s > 0:
            f.shell([(.80, s * .102, .008, .104, .112), (.72, s * .100, .010, .100, .110), (.62, s * .097, .014, .089, .101), (.565, s * .096, .018, .080, .092)], "leather", "thigh_" + sd, nv=14, color=hide, etch="tb", band=.034)
            for z in (.655, .745): wraps(f, "thigh_" + sd, "z", (s * .100, .010, z), (s * .100, .010, z), 1, .108 + (z - .655) * .10, 0, "darkleather", w=.010)
        else: wraps(f, "thigh_" + sd, "z", (s * .102, .008, .80), (s * .096, .018, .59), 6, .104, .085, "cloth", ash, w=.019)
        for z in (.20, .30): f.loft([(z - .012, s * .0905, .064, .066 + (z - .2) * .16, .079 + (z - .2) * .16, .018), (z + .012, s * .091, .064, .068 + (z - .2) * .16, .081 + (z - .2) * .16, .018)], "darkleather", "calf_" + sd, seg=22, thick=.006, caps=False)

    def knife():
        f.prism([(-.026, .06), (-.050, .22), (-.034, .42), (.026, .62), (.028, .36), (.022, .06)], .012, "steel", bevel=.004)
        f.prism([(-.030, .10), (-.052, .22), (-.036, .41), (.010, .56), (-.018, .38), (-.018, .12)], .016, "glow")
        f.box((0, 0, .05), (.085, .026, .022), "gold"); f.tube([(0, 0, -.10), (0, 0, .05)], .0155, "darkleather", seg=8)
        f.loft([(-.135, 0, 0, .006, .006), (-.115, 0, 0, .022, .022), (-.10, 0, 0, .016, .016)], "gold", seg=8)
    weapon(f, "Weapon", "hand_r", fist(f, -1, "r"), knife)
    weapon(f, "Weapon", "hand_l", fist(f, 1, "l"), knife)
    return f


def links(f, pts, r, wire, mat, bone, weights=None):
    """A real chain along a line: each link turned a quarter from the last."""
    pts = [Vector(p) for p in pts]
    run = [0]
    for a, b in zip(pts, pts[1:]): run.append(run[-1] + (b - a).length)
    n = max(2, round(run[-1] / (r * 2.5)))
    for i in range(n):
        d = (i + .5) / n * run[-1]
        k = next(j for j in range(1, len(run)) if d <= run[j] + 1e-6)
        at = pts[k - 1].lerp(pts[k], (d - run[k - 1]) / max(run[k] - run[k - 1], 1e-6))
        way = (pts[k] - pts[k - 1]).normalized()
        M = Matrix.Translation(at) @ way.to_track_quat("Z", "X").to_matrix().to_4x4() @ Matrix.Rotation(rad(90 * (i % 2) + 20), 4, "Z")
        loop = [M @ Vector((r * .72 * math.cos(t), 0, r * 1.5 * math.sin(t))) for t in [j / 8 * math.tau for j in range(9)]]
        f.tube(loop, wire, mat, bone if not weights else weights(d / run[-1]), seg=5)


def chainbound():
    reset()
    arm, body = bring(OUTFIT + "Outfits/Female_Peasant.gltf")
    def char(c):
        g = c.mean(1, keepdims=True)
        return np.where(g > .36, .10 + g * .10, .05 + g * .40).clip(0, .4) * np.array([[1.0, .86, .95]])
    recolor("Peasant_BaseColor", char)
    a2, head = bring(BODY + "Superhero_Female_FullBody.gltf")
    cut_head(head, 1.455)
    a3, hair = bring(HAIR + "Hair_Long.gltf")
    f = Figure(arm, body, "chainbound")
    slim_legs(f, body, .85)
    d = f.at("Head") - (a2.matrix_world @ a2.data.bones["Head"].head_local)
    for o in head + hair:
        o.parent = None
        o.data.transform(Matrix.Translation(d) @ o.matrix_world); o.matrix_world = Matrix()
        for m in list(o.modifiers): o.modifiers.remove(m)
        o.modifiers.new("Armature", "ARMATURE").object = arm
        if o in hair:
            o.vertex_groups.clear(); g = o.vertex_groups.new(name="Head"); g.add(range(len(o.data.vertices)), 1, "REPLACE")
    for a in (a2, a3):
        if a: bpy.data.objects.remove(a)
    f.meshes += head + hair
    # Fiend blood: ash rose skin. Kept far from both team colours.
    recolor("Female_Dark_BaseColor", lambda c: (c.mean(1, keepdims=True) * 1.25 + .06).clip(0, 1) * np.array([[.80, .56, .66]]))
    recolor("Hair", lambda c: (c.mean(1, keepdims=True) * .7).clip(0, 1) * np.array([[.42, .34, .44]]))
    wine, coal, horn = (.30, .13, .22), (.135, .125, .15), (.20, .165, .165)
    H = f.at("Head")
    for s, _ in sides():
        # Horns sweep up, back, and round to a forward point: her outline from any side.
        pts = [(s * .060, H.y - .045, 1.745), (s * .115, H.y - .005, 1.815), (s * .172, H.y + .075, 1.838), (s * .205, H.y + .155, 1.785), (s * .205, H.y + .185, 1.700), (s * .185, H.y + .150, 1.632), (s * .172, H.y + .092, 1.612)]
        # Grown in rings, smooth between them.
        curl, thick, R = [], [], [.036, .035, .031, .026, .019, .011, .002]
        for i in range(43):
            t = i / 42 * 6; k = min(int(t), 5); q = t - k; p0, p1, p2, p3 = [Vector(pts[max(0, min(6, k + j))]) for j in (-1, 0, 1, 2)]
            curl.append(.5 * (2 * p1 + (p2 - p0) * q + (2 * p0 - 5 * p1 + 4 * p2 - p3) * q * q + (3 * p1 - p0 - 3 * p2 + p3) * q ** 3))
            thick.append((R[k] + (R[k + 1] - R[k]) * q) * (1.0 if i % 2 else .90))
        f.tube(curl, thick, "bone", "Head", seg=12, color=horn, smooth=80)
        for k in (1, 2, 3):
            p, q = Vector(pts[k]), Vector(pts[k + 1]); w = (q - p).normalized() * .009
            f.tube([p - w, p + w], [.040, .038, .034][k - 1], "gold", "Head", seg=9)
        almond(f, s, (s * .034, H.y - .112, 1.655), .0165, .0062, 8)
        f.prism([(-.008, .02), (.02, .035), (.115, .055), (.03, -.005), (0, -.018)] if s > 0 else [(.008, .02), (0, -.018), (-.03, -.005), (-.115, .055), (-.02, .035)], .014, "bone", "Head", color=(.60, .43, .50), M=Matrix.Translation((s * .078, H.y - .012, 1.645)))
    # Sleeveless coat: high split collar, laced waist, long tails behind and open legs in front.
    coat = f.shell([(1.468, 0, .045, .118, .108), (1.42, 0, .035, .162, .132), (1.36, 0, .02, .176, .148), (1.26, 0, .012, .166, .150), (1.13, 0, .02, .140, .125), (1.05, 0, .022, .150, .135)], "cloth", "spine_02", color=wine, nu=44, nv=20, thick=.012, weights=lambda o: _torso(o))
    f.emblem(coat, 0, 1.375, .072)
    # A laced corselet over the coat, plates down the middle, gold at every edge.
    def corset(u, v):
        a = u * math.tau; z = 1.300 - v * .225; front = (a + math.pi) % math.tau - math.pi
        rx, ry = np.interp(1 - v, [0, .4, 1], [.160, .152, .180]), np.interp(1 - v, [0, .4, 1], [.145, .137, .163])
        return (rx * math.sin(a), .018 - (ry + .014 * max(0, 1 - abs(front) * 2.2)) * math.cos(a), z + .045 * max(0, 1 - abs(front) * 1.4) * (1 - v) - .035 * max(0, 1 - abs(front) * 1.6) * v)
    f.plate(corset, "darkleather", nu=52, nv=14, closed=True, rim="gold", edges="tb", rim_r=.0055, etch="tb", band=.040, inner=(0, .018, 1.19), weights=lambda o: _torso(o))
    for i in range(4):
        z = 1.285 - i * .048; w = .045 - i * .006; y = -.156 + i * .006
        f.prism([(-w, .016), (0, .026), (w, .016), (w * .8, -.012), (0, -.022), (-w * .8, -.012)], .014, "darksteel", "spine_02", M=Matrix.Translation((0, y - .006, z)), bevel=.003)
    for s, _ in sides():
        for u in (.13, .20): f.tube([Vector(corset((s * u) % 1, v)) * 1.0 + Vector((s * .006, -.004, 0)) for v in (.02, .3, .6, .98)], .0055, "leather", "spine_02", seg=5)
        # Lapels: the coat folds open to a gold line on each side of the throat.
        f.prism([(0, .0), (s * .055, .012), (s * .080, -.040), (s * .012, -.125)], .012, "team", "spine_03", M=Matrix.Translation((s * .020, -.128, 1.455)) @ Matrix.Rotation(rad(-14), 4, "X"), bevel=.003)
        f.tube([(s * .020, -.140, 1.452), (s * .032, -.165, 1.335)], .0055, "gold", "spine_03", seg=5)
    f.shell([(1.55, 0, .087, .146, .123), (1.47, 0, .07, .118, .110), (1.40, 0, .055, .135, .125)], "team", "spine_03", nu=34, nv=12, thick=.012, arc=(-42, 222), etch="tlr", band=.044)
    f.loft([(1.532, 0, .085, .143, .121), (1.548, 0, .085, .145, .123)], "gold", "spine_03", seg=26, thick=.006, caps=False, arc=(-42, 222))
    for z, r in ((1.055, .160), (1.095, .154)): f.loft([(z - .015, 0, .02, r, r - .016), (z + .015, 0, .02, r - .002, r - .018)], "darkleather", "spine_01", seg=24, bevel=.005)
    seal(f, "spine_01", Matrix.Translation((0, -.128, 1.075)), .036)
    for s, _ in sides():
        f.sheet([((s * .012, .165, 1.05), (s * .03, .26, .74), (s * .05, .36, .22)), ((s * .105, .135, 1.05), (s * .16, .22, .74), (s * .235, .30, .20)), ((s * .16, .03, 1.05), (s * .235, .06, .76), (s * .315, .10, .30))], "cloth", "skirt", "pelvis", links=4, rows=24, folds=.026, across=8, color=wine, hem=.02, etch="lrb", band=.060)
    f.sheet([((-.10, .186, 1.06), (-.13, .30, .76), (-.16, .41, .30)), ((.10, .186, 1.06), (.13, .30, .76), (.16, .41, .30))], "team", "cape", "pelvis", links=4, rows=22, folds=.016, across=14, hem=.02, etch="lrb", band=.048)
    f.sheet([((-.065, -.122, 1.05), (-.072, -.16, .84), (-.055, -.19, .58)), ((.065, -.122, 1.05), (.072, -.16, .84), (.055, -.19, .58))], "team", "stole", "pelvis", links=3, rows=16, folds=.008, across=12, hem=.012, etch="lrb", band=.036)
    # A tail with a spade tip, on its own spring.
    line = [(.0, .15, 1.05), (.03, .35, .92), (.07, .48, .70), (.12, .56, .50), (.19, .59, .33), (.27, .57, .22)]
    names = f.chain("tail0", "pelvis", line)
    def along(o, pts=line):
        gs = [o.vertex_groups.new(name=n) for n in names]
        P = [Vector(p) for p in pts]
        for v in o.data.vertices:
            k = min(range(len(names)), key=lambda i: ((P[i] + P[i + 1]) / 2 - v.co).length); gs[k].add([v.index], 1, "REPLACE")
    f.tube([Vector(line[i // 3]).lerp(Vector(line[min(i // 3 + 1, 5)]), (i % 3) / 3) for i in range(16)], [.026 - .0011 * i for i in range(16)], "bone", seg=8, color=(.52, .33, .41), weights=along)
    f.prism([(-.035, 0), (0, .02), (.035, 0), (.012, -.045), (0, -.10), (-.012, -.045)], .014, "bone", names[-1], color=horn, M=Matrix.Translation((.285, .565, .200)) @ Matrix.Rotation(rad(-50), 4, "Y"))
    # The stolen chain: crossed on her back and chest, wound down the right arm.
    links(f, [(-.165, .10, 1.42), (-.06, .182, 1.31), (.06, .178, 1.20), (.150, .10, 1.09)], .021, .0062, "steel", "spine_02")
    links(f, [(-.155, .02, 1.45), (-.075, -.150, 1.36), (.065, -.182, 1.23), (.172, -.06, 1.10)], .021, .0062, "steel", "spine_02")
    for s, sd in sides():
        sh, el, ha = f.at("upperarm_" + sd), f.at("lowerarm_" + sd), f.at("hand_" + sd)
        f.shell([(s * .43, el.y, el.z, .050, .050), (s * .56, el.y - .012, el.z - .004, .054, .052), (s * .70, ha.y, ha.z, .046, .042)], "darkleather", "lowerarm_" + sd, axis="x", nv=14, etch="tb", band=.036)
        f.loft([(s * .69, ha.y, ha.z, .052, .048), (s * .71, ha.y, ha.z, .052, .048)], "gold", "lowerarm_" + sd, axis="x", seg=16, thick=.005, caps=False)
        greave(f, s, sd, "darksteel", "darksteel", "gold")
        if s < 0:
            # A gaoler's shoulder, spiked, on the chain arm only.
            for x, r in ((.10, .084), (.05, .094), (.0, .102)):
                f.shell([(s * (.145 + x), sh.y, sh.z + .012, r * .62, r * .62), (s * (.185 + x), sh.y, sh.z + .012, r * .90, r * .88), (s * (.232 + x), sh.y, sh.z + .010, r, r * .96)], "darksteel", "upperarm_" + sd, axis="x", thick=.008, etch="b", band=.030, rim="gold", rim_r=.004)
            for x, h in ((.19, .085), (.25, .07)): f.tube([(s * x, sh.y + .01, sh.z + .08), (s * (x + .02), sh.y + .015, sh.z + .09 + h)], [.017, .001], "steel", "upperarm_" + sd, seg=7)
            coil = [Vector((s * (.44 + .25 * i / 40), el.y - .008 + .066 * math.cos(i * .785), el.z - .004 + .066 * math.sin(i * .785))) for i in range(41)]
            links(f, coil, .021, .0065, "steel", "lowerarm_" + sd)
        else:
            f.shell([(s * .16, sh.y, sh.z + .008, .066, .064), (s * .21, sh.y, sh.z + .006, .078, .075), (s * .29, sh.y, sh.z, .068, .066)], "team", "upperarm_" + sd, axis="x", thick=.008, etch="b", band=.034)
            wraps(f, "upperarm_" + sd, "x", (s * .33, sh.y, sh.z), (s * .41, el.y, el.z), 2, .056, .053, "darkleather", w=.010)
    # The loose end hangs from her fist and swings; a hook closes it.
    p = fist(f, -1, "r")
    drop = [p, p + Vector((0, 0, -.20)), p + Vector((0, 0, -.40)), p + Vector((0, 0, -.60)), p + Vector((0, 0, -.78))]
    lash = f.chain("lash0", "hand_r", drop)
    n = len(f.gear)
    links(f, drop, .026, .008, "steel", None, weights=lambda t: lash[min(3, int(t * 4))])
    end = drop[-1]
    f.tube([end + Vector(q) for q in ((0, 0, .02), (0, 0, -.05), (.03, 0, -.12), (.095, 0, -.15), (.15, 0, -.11), (.155, 0, -.04))], [.014, .019, .021, .019, .013, .001], "darksteel", lash[-1], seg=8)
    f.gem(end + Vector((0, 0, -.03)), .024, .035, "glow", lash[-1])
    for o in f.gear[n:]: o["part"] = "Weapon"
    return f


def soldier():
    reset()
    arm, body = bring(OUTFIT + "Outfits/Male_Peasant.gltf")
    recolor("Peasant_BaseColor", lambda c: np.repeat((c.mean(1, keepdims=True) * .8), 3, 1) * np.array([[.72, .66, .62]]))
    f = Figure(arm, body, "soldier")
    f.ball((0, -.01, 1.665), .098, "void", "Head", scale=(.9, 1, 1.15))
    f.loft([(1.60, 0, .0, .118, .135), (1.66, 0, .0, .122, .14), (1.75, 0, .002, .115, .132), (1.82, 0, .008, .07, .085), (1.85, 0, .01, .004, .004)], "steel", "Head", seg=18, arc=(-50, 230), thick=.012, caps=False)
    f.loft([(1.685, 0, 0, .165, .18), (1.71, 0, 0, .12, .137)], "steel", "Head", seg=20, thick=.012, caps=False)
    f.loft([(1.71, 0, .0, .124, .141), (1.80, 0, .005, .088, .102), (1.855, 0, .01, .004, .004)], "steel", "Head", seg=18)
    f.box((0, -.132, 1.66), (.022, .02, .12), "steel", "Head")
    for s, _ in sides(): f.box((s * .04, -.106, 1.675), (.028, .02, .008), "glow", "Head", bevel=0)
    f.loft([(1.50, 0, .03, .15, .14), (1.56, 0, .015, .12, .13)], "darksteel", "neck_01", seg=16, bevel=.008)
    f.shell([(.88, 0, .01, .205, .185), (1.02, 0, .01, .18, .165), (1.12, 0, .01, .168, .15), (1.32, 0, .015, .212, .182), (1.42, 0, .025, .212, .168), (1.49, 0, .03, .165, .14), (1.53, 0, .03, .12, .12)][::-1], "team", "spine_02", nu=30, nv=18, thick=.01, etch="b", band=.075,
           weights=lambda o: _torso(o))
    f.emblem(f.gear[-1], 0, 1.30, .095); f.emblem(f.gear[-1], 0, 1.30, .095, -1)
    f.loft([(1.065, 0, .01, .198, .183), (1.115, 0, .01, .196, .18)], "leather", "spine_01", seg=20, bevel=.006)
    for s, sd in sides():
        sh, ha = f.at("upperarm_" + sd), f.at("hand_" + sd)
        f.loft([(s * .15, sh.y - .01, sh.z + .015, .09, .09), (s * .22, sh.y - .01, sh.z + .015, .108, .104), (s * .30, sh.y - .01, sh.z, .10, .098)], "steel", "upperarm_" + sd, axis="x", seg=16, thick=.01, caps=False)
        f.box((s * .80, ha.y - .015, ha.z - .012), (.12, .095, .07), "darkleather", "hand_" + sd, bevel=.022)
        f.loft([(s * .40, sh.y, sh.z, .07, .07), (s * .60, sh.y - .01, sh.z, .062, .062), (s * .75, sh.y - .018, sh.z, .07, .068)], "darkleather", "lowerarm_" + sd, axis="x", seg=14, thick=.008, caps=False)
    def sword():
        f.prism([(-.026, .06), (-.022, .60), (0, .70), (.022, .60), (.026, .06)], .012, "steel", bevel=.004)
        f.box((0, 0, .05), (.17, .03, .026), "gold"); f.tube([(0, 0, -.10), (0, 0, .05)], .016, "leather"); f.ball((0, 0, -.115), .026, "gold")
    weapon(f, "Weapon", "hand_r", fist(f, -1, "r"), sword)
    n = len(f.gear)
    f.loft([(0, 0, 0, .27, .27), (.02, 0, 0, .27, .27)], "team", seg=24, bevel=.006); f.loft([(-.004, 0, 0, .275, .275), (.026, 0, 0, .275, .275)], "steel", seg=24, thick=.022, caps=False)
    f.ball((0, 0, .02), .06, "steel", scale=(1, 1, .7)); seal(f, None, Matrix.Translation((0, 0, .028)) @ Matrix.Rotation(rad(90), 4, "X"), .15, "gold")
    el = f.at("lowerarm_l")
    grip = Vector((el.x + .20, el.y - .02, el.z + .075)); strap(f, grip)
    for o in f.gear[n:]:
        o.data.transform(Matrix.Translation(grip)); o["part"] = "Shield"; o.vertex_groups.clear()
        o.vertex_groups.new(name="shield_0").add(range(len(o.data.vertices)), 1, "REPLACE")
    return f


def _torso(o):
    names = [("pelvis", .95), ("spine_01", 1.09), ("spine_02", 1.2), ("spine_03", 1.36)]
    gs = [(o.vertex_groups.new(name=n), z) for n, z in names]
    for v in o.data.vertices:
        z = v.co.z
        for i, (g, c) in enumerate(gs):
            lo = gs[i - 1][1] if i else -9; hi = gs[i + 1][1] if i + 1 < len(gs) else 99
            w = (z - lo) / (c - lo) if z < c else (hi - z) / (hi - c)
            if i == 0 and z < c or i == 3 and z > c: w = 1
            if w > 0: g.add([v.index], min(w, 1), "REPLACE")


def slim_arms(f, body, k=.6):
    """Thin the arms under a sleeve, down to the wrist."""
    a, b = f.at("upperarm_l"), f.at("hand_l")
    for o in body:
        for v in o.data.vertices:
            p = o.matrix_world @ v.co; t = (abs(p.x) - a.x) / (b.x - a.x)
            if .05 < t < 1:
                c = a.lerp(b, t); w = 1 - (1 - k) * min(1, (t - .05) / .12)
                p.y, p.z = c.y + (p.y - c.y) * w, c.z + (p.z - c.z) * w
                v.co = o.matrix_world.inverted() @ p


def sleeve(f, s, sd, rings, color, trim=None):
    """One cloth sleeve from shoulder to wrist that bends with the elbow."""
    sh, el, ha = f.at("upperarm_" + sd), f.at("lowerarm_" + sd), f.at("hand_" + sd)
    def bend(o):
        up, lo = o.vertex_groups.new(name="upperarm_" + sd), o.vertex_groups.new(name="lowerarm_" + sd)
        for v in o.data.vertices:
            k = max(0, min(1, (abs(v.co.x) - abs(el.x) + .06) / .12)); k = k * k * (3 - 2 * k)
            up.add([v.index], 1 - k, "REPLACE"); lo.add([v.index], k, "REPLACE")
    def ring(x, r, drop=0):
        t = (x - abs(sh.x)) / (abs(ha.x) - abs(sh.x)); c = sh.lerp(ha, t)
        return (s * x, c.y, c.z - drop, r, r * 1.05)
    f.loft([ring(*r) for r in rings], "cloth", "upperarm_" + sd, axis="x", seg=16, thick=.01, caps=False, color=color, weights=bend)
    if trim:
        x, r, d = rings[-1]
        f.loft([ring(x - .022, r * 1.03, d), ring(x + .006, r * 1.05, d)], trim, "lowerarm_" + sd, axis="x", seg=16, thick=.008, caps=False)


def acolyte():
    reset()
    arm, body = bring(OUTFIT + "Outfits/Male_Peasant.gltf")
    recolor("Peasant_BaseColor", lambda c: np.repeat((c.mean(1, keepdims=True) * .75), 3, 1) * np.array([[.66, .62, .66]]))
    f = Figure(arm, body, "acolyte")
    slim_legs(f, body, .66)
    slim_legs(f, body, .82)
    slim_arms(f, body)
    f.ball((0, .0, 1.665), .105, "void", "Head", scale=(.9, 1, 1.2))
    f.loft([(1.50, 0, .03, .165, .15), (1.60, 0, .015, .138, .15), (1.70, 0, .012, .132, .15), (1.80, 0, .03, .10, .125), (1.88, 0, .06, .045, .07), (1.92, 0, .09, .006, .01)], "team", "Head", seg=22, arc=(-58, 238), thick=.014, caps=False)
    for s, _ in sides(): f.box((s * .038, -.108, 1.68), (.03, .02, .01), "glow", "Head", bevel=0)
    f.loft([(1.05, 0, .015, .176, .160), (1.18, 0, .015, .172, .152), (1.32, 0, .02, .200, .168), (1.44, 0, .025, .180, .145)], "cloth", "spine_02", seg=20, thick=.01, caps=False, color=(.30, .28, .31), weights=lambda o: _torso(o))
    o = f.shell([(1.53, 0, .03, .12, .125), (1.44, 0, .025, .205, .165), (1.33, 0, .02, .238, .193)], "team", "spine_03", nu=28, nv=8, thick=.012, etch="b", band=.060)
    f.emblem(o, 0, 1.43, .062)
    cols = []
    for i in range(8):
        a = rad(-90 + i * 360 / 7); ca, sa = math.cos(a), math.sin(a)
        cols.append(((.19 * ca, .01 + .178 * sa, 1.10), (.23 * ca, .015 + .21 * sa, .7), (.27 * ca, .02 + .25 * sa, .15)))
    f.sheet(cols, "cloth", "skirt", "pelvis", links=2, rows=14, folds=.022, across=4, color=(.30, .28, .31), etch="b", band=.080)
    f.loft([(1.06, 0, .01, .20, .186), (1.115, 0, .01, .198, .184)], "leather", "spine_01", seg=18, bevel=.006)
    for s, sd in sides():
        ha, el = f.at("hand_" + sd), f.at("lowerarm_" + sd)
        sleeve(f, s, sd, [(.17, .092, 0), (.26, .088, 0), (.36, .078, 0), (.44, .074, 0), (.52, .076, 0), (.62, .088, .008), (.71, .105, .02)], (.30, .28, .31), "team")
        f.box((s * .80, ha.y - .015, ha.z - .012), (.12, .09, .06), "darkleather", "hand_" + sd, bevel=.022)
    def rod():
        f.tube([(0, 0, -.30), (0, 0, .45)], .016, "wood", seg=7); f.loft([(.43, 0, 0, .02, .02), (.47, 0, 0, .045, .045), (.50, 0, 0, .03, .03)], "gold", seg=10); f.gem((0, 0, .56), .04, .075, "glow")
    weapon(f, "Weapon", "hand_r", fist(f, -1, "r"), rod)
    return f


def colossus():
    """A shrine that learned to walk: stone blocks bound to the rig."""
    reset()
    arm, body = bring(OUTFIT + "Outfits/Male_Peasant.gltf")
    for o in body: bpy.data.objects.remove(o)
    f = Figure(arm, [], "colossus")
    rnd = random.Random(11)
    def rock(at, size, bone, rot=(0, 0, 0), mat="stone", cut=.16):
        me = bpy.data.meshes.new("rock"); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
        for v in bm.verts:
            c = v.co; k = 1 - cut * (abs(c.x) * abs(c.y) + abs(c.y) * abs(c.z) + abs(c.x) * abs(c.z)) * 1.4
            v.co = Vector((c.x * size[0], c.y * size[1], c.z * size[2])) * k + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * min(size) * .055
        bm.transform(Matrix.Translation(at) @ Euler([rad(a) for a in rot]).to_matrix().to_4x4()); bm.to_mesh(me); bm.free()
        return f.add(me, mat, bone, bevel=min(size) * .05, smooth=25)
    # Three masses are read from across the court: a chest like a gatehouse, a
    # helm, and two fists. Everything between them is thin and lit from inside.
    rock((0, .05, 1.43), (.86, .56, .50), "spine_03", (-5, 0, 0), cut=.10)
    # The shrine it was cut from: an arched niche with the pact burning in it.
    # It is on the back, because that is the side its own team walks behind.
    # The beast stoops, so the shrine is cut leaning and stands upright in play.
    lean = Euler((rad(-46), 0, 0)); M = lean.to_matrix()
    def on(x, up, out): return Vector((0, .20, 1.24)) + M @ Vector((x, out, up))
    rock(on(0, 0, -.02), (.62, .26, .56), "spine_03", (-46, 0, 0), cut=.06)
    f.box(on(0, .0, .11), (.34, .03, .36), "void", "spine_03", rot=lean, bevel=.004)
    f.tube([on(.19 * math.cos(t), .08 + .19 * math.sin(t), .13) for t in [rad(i * 18) for i in range(11)]], .045, "stone", "spine_03", seg=6)
    for s in (1, -1): f.box(on(s * .19, -.05, .13), (.09, .09, .27), "stone", "spine_03", rot=lean, bevel=.012)
    f.box(on(0, -.20, .14), (.52, .13, .06), "stone", "spine_03", rot=lean, bevel=.012)
    f.ball(on(0, .02, .13), .085, "glow", "spine_03", scale=(.75, 1.2, 1.2), sub=2)
    seal(f, "spine_03", Matrix.Translation((0, -.245, 1.36)), .13, "glow")
    # The waist is a column of light held between two slabs.
    f.ball((0, .02, 1.04), .13, "glow", "spine_01", scale=(1.1, 1, .8), sub=2)
    rock((0, .02, .93), (.46, .36, .20), "pelvis", cut=.10)
    # Helm: one tall block with a brow, a long sight and a broken crest.
    f.ball((0, -.10, 1.66), .10, "glow", "neck_01", sub=2)
    rock((0, -.20, 1.80), (.36, .38, .34), "Head", (6, 0, 0), cut=.10)
    rock((0, -.40, 1.90), (.40, .10, .10), "Head", (12, 0, 0), cut=.05)
    rock((0, -.38, 1.70), (.24, .10, .12), "Head", (-8, 0, 0), cut=.08)
    f.box((0, -.392, 1.815), (.27, .03, .035), "glow", "Head", bevel=.006)
    for s in (1, -1):
        base = Vector((s * .15, -.16, 1.93))
        trunk = [base, base + Vector((s * .15, .02, .10)), base + Vector((s * .30, -.02, .27)), base + Vector((s * .30, -.08, .50)), base + Vector((s * .22, -.12, .68))]
        f.tube(trunk, [.050, .046, .038, .026, .005], "bone", "Head", seg=7)
        for i, d in ((1, (.16, -.12, .06)), (2, (.20, -.06, .12)), (3, (.14, -.02, .16))):
            p = trunk[i]; f.tube([p, p + Vector((s * d[0] * .6, d[1] * .5, d[2] * .5)), p + Vector((s * d[0], d[1], d[2] * 1.3))], [.028, .020, .003], "bone", "Head", seg=6)
    for s, sd in sides():
        # A roof of stone on each shoulder, moss where the rain sits.
        rock((s * .42, .05, 1.56), (.34, .44, .20), "upperarm_" + sd, (0, s * 14, 0), cut=.08)
        f.ball((s * .42, .06, 1.665), .15, "moss", "upperarm_" + sd, scale=(1.1, 1.25, .22), sub=2)
        f.ball((s * .40, .05, 1.42), .115, "glow", "upperarm_" + sd, sub=2)
        rock((s * .49, .05, 1.42), (.17, .20, .20), "upperarm_" + sd, cut=.08)
        f.ball((s * .575, .05, 1.42), .085, "glow", "lowerarm_" + sd, sub=2)
        rock((s * .69, .05, 1.42), (.22, .30, .30), "lowerarm_" + sd, cut=.08)
        f.loft([(s * .765, .05, 1.42, .175, .175), (s * .80, .05, 1.42, .175, .175)], "gold", "lowerarm_" + sd, axis="x", seg=12, thick=.02, caps=False)
        # The fist: one block, with knuckles cut into its end.
        rock((s * .95, .04, 1.42), (.32, .42, .40), "hand_" + sd, cut=.10)
        for k in range(3): rock((s * 1.10, -.09 + k * .13, 1.42), (.09, .115, .34), "hand_" + sd, cut=.06)
        f.ball((s * .13, .0, .80), .10, "glow", "thigh_" + sd, sub=2)
        rock((s * .15, .0, .66), (.24, .28, .22), "thigh_" + sd, cut=.08)
        f.ball((s * .14, .0, .52), .085, "glow", "calf_" + sd, sub=2)
        rock((s * .15, .0, .30), (.30, .34, .36), "calf_" + sd, cut=.08)
        rock((s * .15, -.05, .065), (.34, .46, .13), "foot_" + sd, cut=.06)
    f.ball((.10, .22, 1.69), .20, "moss", "spine_03", scale=(1.4, .7, .20), sub=2)
    f.sheet([((-.13, -.16, 1.02), (-.15, -.20, .80), (-.16, -.20, .52)), ((.13, -.16, 1.02), (.15, -.20, .80), (.16, -.20, .52))], "team", "tabf", "pelvis", links=3, rows=7, trim="gold", across=6, hem=.06)
    # Stone and moss are textured in game: lay UVs from the three sides, in metres.
    for o in f.gear:
        kind = o.data.materials[0].name.split(".")[0] if o.data.materials else ""
        if kind not in ("stone", "moss"): continue
        if kind == "moss":
            for v in o.data.vertices: v.co += Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-.4, 1.2))) * .014
        uv = o.data.uv_layers.new(name="UVMap"); shift = rnd.random()
        for p in o.data.polygons:
            n = p.normal; ax = max(range(3), key=lambda k: abs(n[k])); a, b = [(1, 2), (0, 2), (0, 1)][ax]
            for li in p.loop_indices:
                c = o.data.vertices[o.data.loops[li].vertex_index].co
                uv.data[li].uv = (c[a] + shift, c[b] + shift)
    return f


ALL = dict(oathwarden=oathwarden, ruinscribe=ruinscribe, thornwright=thornwright, lanternkeeper=lanternkeeper, ashrunner=ashrunner, chainbound=chainbound, soldier=soldier, acolyte=acolyte, colossus=colossus)

if __name__ == "__main__":
    for name in (sys.argv[1:] or ALL):
        plain = dict(COLORS)
        f = ALL[name]()
        shrink_images(1024)
        f.finish(os.path.abspath(f"{ROOT}/assets/figures/{name}.glb"), dict(colossus=0, soldier=1024, acolyte=1024).get(name, 2048))
        COLORS.update(plain)
