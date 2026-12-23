"""Builds the arena's stone kit into assets/stage/kit.glb. One mesh per piece.
The front of a wall piece is at y = 0 and faces -Y; everything grows away from it.
Vertex colour: R shade (hand painted light and dark), G how much moss grows."""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix, noise

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
rad = math.radians
MATS = ["brick", "rubble", "trim", "gold", "glow", "water", "cloth"]
METRES = {"brick": 3.2, "rubble": 3.6, "trim": 4.0}


class Piece:
    def __init__(self, name, seed=0):
        self.name, self.parts, self.rnd = name, [], random.Random(name + str(seed))

    def mesh(self, bm, mat, bevel=0.0, M=None):
        if M: bm.transform(M)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new("p", me); bpy.context.collection.objects.link(o)
        for m in MATS: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        for p in me.polygons: p.material_index = MATS.index(mat)
        if bevel:
            bpy.context.view_layer.objects.active = o
            b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 2; b.limit_method = "ANGLE"; b.angle_limit = rad(40)
            bpy.ops.object.modifier_apply(modifier="b")
        self.parts.append(o); return o

    def block(self, c, s, mat="trim", bevel=.04, rough=0.0, rot=0.0, taper=1.0):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k = taper if v.co.z > 0 else 1
            v.co = Vector((v.co.x * s[0] * k, v.co.y * s[1] * k, v.co.z * s[2])) + Vector([self.rnd.uniform(-rough, rough) for _ in range(3)])
        return self.mesh(bm, mat, bevel, Matrix.Translation(c) @ Matrix.Rotation(rot, 4, "Z"))

    def curtain(self, cols, y0, y1, mat="brick", bevel=0.0, M=None):
        """A solid wall from columns of (x0, x1, bottom0, bottom1, top0, top1)."""
        bm = bmesh.new()
        for x0, x1, b0, b1, t0, t1 in cols:
            if x1 - x0 < 1e-4: continue
            v = [bm.verts.new(p) for p in ((x0, y0, b0), (x1, y0, b1), (x1, y0, t1), (x0, y0, t0), (x0, y1, b0), (x1, y1, b1), (x1, y1, t1), (x0, y1, t0))]
            for f in ((0, 1, 2, 3), (5, 4, 7, 6), (3, 2, 6, 7), (1, 0, 4, 5), (4, 0, 3, 7), (1, 5, 6, 2)):
                bm.faces.new([v[i] for i in f])
        # Faces shared by neighbouring columns are inside the wall: drop them.
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005)
        seen = {}
        for f in bm.faces: seen.setdefault(tuple(sorted(v.index for v in f.verts)), []).append(f)
        bm.verts.index_update(); seen = {}
        for f in bm.faces: seen.setdefault(tuple(sorted(v.index for v in f.verts)), []).append(f)
        bmesh.ops.delete(bm, geom=[f for fs in seen.values() if len(fs) > 1 for f in fs], context="FACES")
        return self.mesh(bm, mat, bevel, M)

    def lathe(self, prof, mat="trim", seg=8, at=(0, 0, 0), bevel=.03, turn=.5):
        bm = bmesh.new(); rows = []
        for r, z in prof:
            rows.append([bm.verts.new((at[0] + r * math.cos((i + turn) / seg * math.tau), at[1] + r * math.sin((i + turn) / seg * math.tau), at[2] + z)) for i in range(seg)])
        for a, b in zip(rows, rows[1:]):
            for i in range(seg): bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
        bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
        return self.mesh(bm, mat, bevel)

    def rib(self, pts, w, d, y, mat="trim", bevel=.025):
        """A square moulding that follows points (x, z) at depth y."""
        bm = bmesh.new(); rows = []
        for i, p in enumerate(pts):
            a, b = Vector(pts[max(i - 1, 0)]), Vector(pts[min(i + 1, len(pts) - 1)]); t = (b - a).normalized(); n = Vector((-t.y, t.x))
            c = Vector(p)
            q = [(c + n * w / 2, y), (c - n * w / 2, y), (c - n * w / 2, y + d), (c + n * w / 2, y + d)]
            rows.append([bm.verts.new((v.x, yy, v.y)) for v, yy in q])
        for a, b in zip(rows, rows[1:]):
            for i in range(4): bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
        bm.faces.new(rows[0]); bm.faces.new(rows[-1][::-1])
        return self.mesh(bm, mat, bevel)

    def finish(self, moss=.6, ground=1.2):
        """Join, box project the UVs in metres, and paint."""
        bpy.ops.object.select_all(action="DESELECT")
        for o in self.parts: o.select_set(True)
        bpy.context.view_layer.objects.active = self.parts[0]
        if len(self.parts) > 1: bpy.ops.object.join()
        o = self.parts[0]; o.name = self.name; me = o.data; me.name = self.name
        bpy.ops.object.shade_smooth_by_angle(angle=rad(32))
        uv = me.uv_layers.new(name="UV"); col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER"); me.color_attributes.active_color = col
        curve = [0.0] * len(me.vertices); cnt = [0] * len(me.vertices)
        for e in me.edges:
            a, b = e.vertices; d = me.vertices[b].co - me.vertices[a].co; l = d.length
            if l < 1e-6: continue
            d /= l; curve[a] -= me.vertices[a].normal.dot(d); curve[b] += me.vertices[b].normal.dot(d); cnt[a] += 1; cnt[b] += 1
        for p in me.polygons:
            n = p.normal; ax = max(range(3), key=lambda i: abs(n[i])); k = METRES.get(me.materials[p.material_index].name, 3)
            for li in p.loop_indices:
                v = me.vertices[me.loops[li].vertex_index]; c = v.co
                uv.data[li].uv = ((c.y, c.z) if ax == 0 else (c.x, c.z) if ax == 1 else (c.x, c.y)) if k is None else tuple(q / k for q in ((c.y, c.z) if ax == 0 else (c.x, c.z) if ax == 1 else (c.x, c.y)))
                edge = max(-.35, min(.4, curve[v.index] / max(cnt[v.index], 1) * .9))
                low = max(0, 1 - c.z / ground) if ground else 0
                s = .70 + edge - low * .22 + .10 * noise.noise(c * .7)
                g = max(0, noise.noise(c * .9 + Vector((7, 3, 1))) + .25) * moss * (1.2 if n.z > .5 else .45 + low * .8)
                col.data[li].color = (max(.1, min(1, s)), max(0, min(1, g)), 0, 1)
        return o


def pointed(w, spring, n=9, sharp=1.35):
    """Points of a pointed arch opening of half width w, left to right."""
    r = w * sharp; out = []
    top = math.acos((r - w) / r)
    for i in range(n + 1):
        a = top * i / n; out.append((-(w) + r - r * math.cos(a), spring + r * math.sin(a)))
    return out + [(-x, z) for x, z in out[-2::-1]]


def jagged(rnd, x0, x1, hi, drop, step=.55):
    """A broken top: whole courses of stone missing."""
    x, out = x0, []
    h = hi - rnd.random() * drop
    while x < x1 - .01:
        nx = min(x1, x + step * rnd.uniform(.7, 1.6)); out.append((x, nx, h)); x = nx
        h = max(hi - drop, min(hi, h + rnd.choice((-2, -1, -1, 0, 1, 1, 2)) * .27))
    return out


def over_arch(arch, tops, x0, x1):
    """Columns for the wall above an opening, under a stepped top."""
    xs = sorted({x0, x1, *[p[0] for p in arch], *[t[0] for t in tops], *[t[1] for t in tops]})
    xs = [x for x in xs if x0 - 1e-6 <= x <= x1 + 1e-6]
    def bot(x):
        if x <= arch[0][0] or x >= arch[-1][0]: return 0
        for (xa, za), (xb, zb) in zip(arch, arch[1:]):
            if xa <= x <= xb: return za + (zb - za) * (x - xa) / max(xb - xa, 1e-6)
    cols = []
    for a, b in zip(xs, xs[1:]):
        m = (a + b) / 2; t = next(t[2] for t in tops if t[0] - 1e-6 <= m <= t[1] + 1e-6)
        inside = arch[0][0] < m < arch[-1][0]
        cols.append((a, b, (bot(a) or arch[0][1]) if inside else 0, (bot(b) or arch[0][1]) if inside else 0, t, t))
    return cols


def wall(name, high, drop, niche=True, banner=False):
    p = Piece(name)
    p.block((0, .55, .32), (4.02, 1.1, .64), "trim", .05); p.block((0, .60, .72), (4.0, 1.0, .18), "trim", .05)
    tops = jagged(p.rnd, -2, 2, high, drop) if drop else [(-2, 2, high)]
    if niche:
        arch = pointed(.95, 1.75)
        p.curtain([(c[0], c[1], max(c[2], .75), max(c[3], .75), c[4], c[5]) for c in over_arch(arch, tops, -2, 2)], .16, 1.1, "brick")
        p.curtain([(-1, 1, .8, .8, 3.4, 3.4)], .52, 1.0, "rubble")
        p.rib([(-.95, .8)] + arch + [(.95, .8)], .20, .16, .06); p.block((0, .36, .84), (2.0, .5, .12), "trim", .03)
    else:
        p.curtain([(a, b, .75, .75, t, t) for a, b, t in tops], .16, 1.1, "brick")
    # A stepped buttress at one end, so a run of pieces gets a rhythm.
    p.block((-2, .34, 1.0), (.72, .68, 2.0), "trim", .06); p.block((-2, .42, 2.3), (.56, .56, .8), "trim", .05); p.block((-2, .48, 2.85), (.5, .44, .5), "trim", .05, taper=.45)
    if not drop:
        p.block((0, .58, high + .08), (4.02, 1.22, .2), "trim", .05)
        for i in range(3): p.block((-1.33 + i * 1.33, .5, high + .48), (.72, .7, .62), "brick", .05)
    else:
        for i in range(5):
            x = p.rnd.uniform(-1.8, 1.8); p.block((x, p.rnd.uniform(.3, .9), next(t for a, b, t in tops if a <= x <= b) + .1), (p.rnd.uniform(.3, .55), .4, .24), "trim", .04, .03, p.rnd.uniform(-.5, .5))
    return p.finish()


def arch(name, w, spring, thick, high, drop, jamb=1.0):
    p = Piece(name); a = pointed(w, spring, 12, 1.25)
    tops = jagged(p.rnd, -w - jamb, w + jamb, high, drop, .8)
    p.curtain(over_arch(a, tops, -w - jamb, w + jamb), -thick / 2, thick / 2, "brick")
    for y in (-thick / 2 - .14, thick / 2 - .08): p.rib([(-w, 0)] + a + [(w, 0)], .42 * min(1.6, w / 3), .22, y)
    p.rib([(-w - .32 * w / 3, .6)] + [(x * (1 + .13), z + .12 * w / 3 * 1.0 + .1) for x, z in a] + [(w + .32 * w / 3, .6)], .16, thick + .16, -thick / 2 - .08)
    for s in (-1, 1):
        p.block((s * (w + jamb * .45), 0, .45), (jamb * 1.15, thick + .5, .9), "trim", .07); p.block((s * (w + jamb * .45), 0, spring), (jamb * 1.05, thick + .4, .36), "trim", .06)
        p.block((s * (w + jamb * .75), 0, spring + .9), (jamb * .8, thick * .8, 1.6), "trim", .07, taper=.7)
    key = max(z for _, z in a); p.block((0, 0, key + .12), (.6 * w / 3, thick + .5, .9 * w / 3 + .2), "trim", .06, taper=1.2)
    return p.finish()


def column(name, r, h, broken):
    p = Piece(name)
    p.block((0, 0, .16), (r * 2, r * 2, .32), "trim", .05); p.lathe([(r * .98, .32), (r * .98, .5), (r * .78, .68), (r * .72, .74)], seg=12)
    top = h if not broken else h * .55
    p.lathe([(r * .66, .72), (r * .64, top * .5), (r * .60, top)], "trim", 12, bevel=.02)
    for i in range(6):
        t = i / 6 * math.tau; p.lathe([(r * .13, .74), (r * .12, top - (.0 if not broken else p.rnd.uniform(.1, .7)))], "trim", 6, (r * .62 * math.cos(t), r * .62 * math.sin(t), 0), .01)
    if broken:
        for i in range(4): p.block((p.rnd.uniform(-.25, .25) * r, p.rnd.uniform(-.25, .25) * r, top + .05), (r * .6, r * .5, p.rnd.uniform(.2, .6)), "trim", .05, .05, p.rnd.random() * 3)
    else:
        p.lathe([(r * .7, top - .1), (r * .95, top + .35), (r * 1.02, top + .5)], seg=8); p.block((0, 0, top + .64), (r * 2.1, r * 2.1, .28), "trim", .06)
    return p.finish()


def lancet_wall(name, w, h, windows, drop, rose=False):
    """A tall stretch of the old cathedral for the skyline."""
    p = Piece(name); half = w / 2; cell = w / windows; ow = cell * .30
    tops = jagged(p.rnd, -half, half, h, drop, 1.3)
    if rose: tops = [(a, b, max(h * .5, h - abs((a + b) / 2) * 1.15 - p.rnd.random() * drop * .4)) for a, b, _ in tops]
    cols = []
    for i in range(windows):
        cx = -half + cell * (i + .5); a = [(x + cx, z) for x, z in pointed(ow, h * .52, 7)]
        cols += over_arch(a, tops, cx - cell / 2, cx + cell / 2)
        p.rib([(cx - ow, 1.6)] + a + [(cx + ow, 1.6)], .28, .3, -.12)
        p.curtain([(cx - ow, cx + ow, 0, 0, 1.6, 1.6)], .1, 1.0); p.block((cx, .4, 1.65), (ow * 2.3, 1.1, .22), "trim", .05)
        p.block((cx, .4, h * .30), (.16, .24, h * .56 - 1.6 + 1.2), "trim", .03)
        z = h * .52; p.rib([(cx - ow, z)] + [(cx - ow / 2 + x, zz) for x, zz in pointed(ow / 2, z, 5)] , .14, .22, .3); p.rib([(cx + ow / 2 + x, zz) for x, zz in pointed(ow / 2, z, 5)], .14, .22, .3)
    p.curtain(cols, 0, 1.1, "brick")
    for i in range(windows + 1):
        x = -half + cell * i; q = next((t for a, b, t in tops if a - .01 <= min(max(x, -half + .01), half - .01) <= b + .01), h)
        p.block((x, -.25, q * .28), (.9, 1.0, q * .56), "trim", .08); p.block((x, -.05, q * .68), (.7, .7, q * .3), "trim", .08); p.block((x, .1, q * .87), (.55, .5, q * .16), "trim", .06, taper=.3)
    p.block((0, .3, .4), (w, 1.7, .8), "trim", .08)
    return p.finish(ground=3)


def spire(name, h):
    p = Piece(name)
    for i, (r, z0, z1) in enumerate(((2.6, 0, h * .3), (2.3, h * .3, h * .55), (2.0, h * .55, h * .78))):
        p.block((0, 0, (z0 + z1) / 2), (r * 2, r * 2, z1 - z0), "brick", .08); p.block((0, 0, z1), (r * 2 + .5, r * 2 + .5, .4), "trim", .08)
        for sx in (-1, 1):
            for sy in (-1, 1): p.block((sx * r, sy * r, (z0 + z1) / 2), (.8, .8, z1 - z0 + .6), "trim", .08); 
        for k in range(4):
            a = pointed(r * .38, (z1 - z0) * .62, 6); bm_y = -r - .06
            o = p.curtain([(q[0], n[0], (z1 - z0) * .22, (z1 - z0) * .22, q[1], n[1]) for q, n in zip(a, a[1:])], bm_y, bm_y + .1, "glow" if False else "rubble")
            o.data.transform(Matrix.Rotation(k * math.pi / 2, 4, "Z") @ Matrix.Translation((0, 0, z0)))
            o = p.rib([(-r * .38, (z1 - z0) * .22)] + a + [(r * .38, (z1 - z0) * .22)], .25, .3, -r - .2); o.data.transform(Matrix.Rotation(k * math.pi / 2, 4, "Z") @ Matrix.Translation((0, 0, z0)))
    p.lathe([(2.3, h * .78), (1.2, h * .93), (.12, h * 1.18)], "trim", 8)
    for sx in (-1, 1):
        for sy in (-1, 1): p.lathe([(.45, h * .78), (.4, h * .84), (.03, h * .95)], "trim", 6, (sx * 2, sy * 2, 0))
    return p.finish(ground=4)


def tower():
    p = Piece("tower")
    p.lathe([(2.0, 0), (2.0, .42)], seg=8, bevel=.06); p.lathe([(1.72, .42), (1.72, .85), (1.45, 1.05)], seg=8, bevel=.05)
    p.lathe([(1.22, 1.0), (1.08, 4.6)], "brick", 8, bevel=.03)
    for i in range(8):
        a = (i + .5) / 8 * math.tau; p.block((1.18 * math.cos(a), 1.18 * math.sin(a), 2.8), (.26, .26, 3.7), "trim", .04, rot=a)
    for i in range(4):
        a = i / 4 * math.tau; q = pointed(.3, 2.9, 5)
        o = p.rib([(-.3, 1.5)] + q + [(.3, 1.5)], .13, .16, -1.22); o.data.transform(Matrix.Rotation(a, 4, "Z"))
        o = p.curtain([(m[0], n[0], 1.5, 1.5, m[1], n[1]) for m, n in zip(q, q[1:])], -1.14, -1.08, "glow"); o.data.transform(Matrix.Rotation(a, 4, "Z"))
    p.lathe([(1.12, 4.5), (1.6, 5.05), (1.66, 5.35), (1.5, 5.42)], seg=8, bevel=.05); p.lathe([(1.67, 5.12), (1.67, 5.22)], "gold", 8, bevel=.02)
    for i in range(4):
        a = (i + .5) / 4 * math.tau; c, s = math.cos(a), math.sin(a)
        pts = [(1.25, 5.3), (1.62, 6.0), (1.55, 6.8), (1.05, 7.6), (.8, 8.1)]
        for (r0, z0), (r1, z1), w in zip(pts, pts[1:], (.42, .36, .28, .18)):
            d = Vector((r1 - r0, 0, z1 - z0)); m = Vector(((r0 + r1) / 2, 0, (z0 + z1) / 2))
            bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
            for v in bm.verts: v.co = Vector((v.co.x * w * (.8 if v.co.z > 0 else 1), v.co.y * w * (.8 if v.co.z > 0 else 1), v.co.z * (d.length + .12)))
            p.mesh(bm, "trim", .04, Matrix.Rotation(a, 4, "Z") @ Matrix.Translation(m) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
    return p.finish(.4)


def broken(src, name, *cuts):
    """A piece of a finished piece, cut on a slant: what stands or falls when it breaks.
    Each cut is (height on the axis, normal, True to keep the side the normal points away from)."""
    o = src.copy(); o.data = src.data.copy(); o.name = o.data.name = name; bpy.context.collection.objects.link(o)
    bm = bmesh.new(); bm.from_mesh(o.data); uv = bm.loops.layers.uv.active
    for z, n, over in cuts:
        g = list(bm.verts) + list(bm.edges) + list(bm.faces)
        r = bmesh.ops.bisect_plane(bm, geom=g, plane_co=(0, 0, z), plane_no=Vector(n).normalized(), clear_outer=over, clear_inner=not over)
        edges = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        for f in bmesh.ops.holes_fill(bm, edges=edges, sides=0)["faces"]:
            f.material_index = MATS.index("rubble"); f.smooth = False
            for l in f.loops: l[uv].uv = (l.vert.co.x, l.vert.co.y)
    bm.to_mesh(o.data); bm.free(); return o


def crystal(name, r, h):
    p = Piece(name); bm = bmesh.new(); rows = []
    for k, z in ((.0, -h * .5), (.62, -h * .2), (1, h * .08), (.55, h * .32), (0, h * .5)):
        rows.append([bm.verts.new((r * k * math.cos(i / 6 * math.tau), r * k * math.sin(i / 6 * math.tau), z + (.04 * h * math.sin(i * 2.1) if 0 < k < 1 else 0))) for i in range(6)])
    for a, b in zip(rows, rows[1:]):
        for i in range(6): bm.faces.new((a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i]))
    p.mesh(bm, "glow"); o = p.finish(0, 0); [setattr(f, "use_smooth", False) for f in o.data.polygons]; return o


def core():
    p = Piece("core")
    for i, (r, z) in enumerate(((2.6, .3), (2.15, .62), (1.7, .95))): p.lathe([(r, z - .33), (r, z)], seg=12, bevel=.05)
    p.lathe([(1.0, .95), (.8, 1.5), (.95, 1.75)], seg=8, bevel=.05); p.lathe([(.98, 1.6), (.98, 1.7)], "gold", 8, bevel=.02)
    R = 2.35; pts = [(R * math.cos(t), 4.3 + R * math.sin(t)) for t in [rad(68 + i * 318 / 40) for i in range(41)]]
    p.rib(pts, .52, .62, -.31, "trim", .07); p.rib([(x * .998, 4.3 + (z - 4.3) * .998) for x, z in pts], .16, .78, -.39, "gold", .02)
    for i in range(14):
        t = rad(80 + i * 294 / 13); c = Vector((R * math.cos(t), 0, 4.3 + R * math.sin(t)))
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bm.transform(Matrix.Diagonal((.1, .72, .26, 1))); p.mesh(bm, "glow", 0, Matrix.Translation(c) @ Matrix.Rotation(-t + rad(90), 4, "Y"))
    for s in (-1, 1): p.block((s * 1.75, 0, 1.7), (.7, .9, 1.7), "trim", .07, taper=.75)
    return p.finish(.2)


def ruin(name, w):
    p = Piece(name); tops = jagged(p.rnd, -w / 2, w / 2, 2.1, 1.25, .5)
    p.curtain([(a, b, 0, 0, t, t) for a, b, t in tops], -.5, .5, "brick"); p.block((0, 0, .18), (w, 1.18, .36), "trim", .05)
    for i in range(5): p.block((p.rnd.uniform(-w / 2, w / 2), p.rnd.uniform(-.5, .5), .2 + 0), (p.rnd.uniform(.3, .6), .4, .34), "trim", .05, .04, p.rnd.random() * 3)
    return p.finish(1)


def font():
    p = Piece("font"); p.lathe([(1.5, 0), (1.5, .25)], seg=12, bevel=.05); p.lathe([(.7, .25), (.5, .7), (.9, .95), (1.32, 1.1), (1.36, 1.35), (1.18, 1.35), (1.1, 1.18)], seg=12, bevel=.03)
    p.lathe([(1.12, 1.17), (1.12, 1.25)], "water", 12, bevel=0); p.lathe([(.28, 1.1), (.2, 2.2), (.42, 2.5)], seg=8); return p.finish(.8)


def rubble_pile(name):
    p = Piece(name)
    for i in range(11):
        r = p.rnd.uniform(0, 1.2); a = p.rnd.random() * 6.3; s = p.rnd.uniform(.25, .65) * (1.3 - r * .5)
        p.block((r * math.cos(a), r * math.sin(a), s * .3), (s, s * .8, s * .7), p.rnd.choice(("trim", "trim", "brick")), .05, .05, a * 2)
    return p.finish(1)


def stairs():
    p = Piece("stairs")
    for i in range(5): p.block((0, i * .4 + .2, .1 + i * .2), (6, .42 + (4 - i) * 0, .2 + i * .4 * 0 + .02), "trim", .03)
    return p.finish()


def plinth():
    p = Piece("plinth"); p.block((0, 0, .25), (2.2, 2.2, .5), "trim", .06); p.block((0, 0, 1.25), (1.7, 1.7, 1.6), "brick", .05); p.block((0, 0, 2.15), (2.0, 2.0, .3), "trim", .06); return p.finish()


def bridge():
    p = Piece("bridge"); n = 5; w = 9.0
    for i in range(n):
        cx = (i - (n - 1) / 2) * w; a = [(x + cx, z) for x, z in pointed(3.3, 8, 8, 1.05)]
        p.curtain(over_arch(a, [(cx - w / 2, cx + w / 2, 14)], cx - w / 2, cx + w / 2), -1.6, 1.6, "brick"); p.rib(a, .5, 3.5, -1.75)
        p.block((cx - w / 2, 0, 4.5), (2.0, 4.0, 9), "trim", .1)
    p.block((0, 0, 14.2), (n * w, 3.9, .5), "trim", .1); p.block((0, -1.7, 14.9), (n * w, .4, 1), "brick", .05); p.block((0, 1.7, 14.9), (n * w, .4, 1), "brick", .05)
    return p.finish(ground=5)


def ridge(name, seed):
    """Far mountains, a long jagged strip."""
    p = Piece(name); bm = bmesh.new(); n = 46; rows = []
    for j, (d, k) in enumerate(((0, 0), (14, .45), (26, .85), (34, 1.0), (50, .5), (70, 0))):
        rows.append([bm.verts.new(((i / n - .5) * 260, d + 5 * noise.noise(Vector((i * .5, j, seed))), k * (26 + 30 * noise.noise(Vector((i * .11, seed, 0))) + 12 * noise.noise(Vector((i * .42, j * .6, seed)))) * math.sin(math.pi * (i / n * .9 + .05)) - 2)) for i in range(n + 1)])
    for a, b in zip(rows, rows[1:]):
        for i in range(n): bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    p.mesh(bm, "rubble"); o = p.finish(0, 0); [setattr(f, "use_smooth", False) for f in o.data.polygons]; return o


bpy.ops.wm.read_factory_settings(use_empty=True)
wall("wall_low_a", 3.0, 0); wall("wall_low_b", 3.3, 1.1); wall("wall_low_c", 2.9, .9, False)
wall("wall_high_a", 5.4, 0); wall("wall_high_b", 6.2, 2.0); wall("wall_high_c", 5.0, 1.6)
arch("arch_side", 3.0, 2.6, 1.6, 7.4, 1.2, 1.1); arch("arch_grand", 7.4, 4.6, 2.2, 15.5, 3.2, 1.7)
column("column", .8, 5.4, False); column("column_broken", .8, 5.4, True)
lancet_wall("nave", 18, 17, 3, 6); lancet_wall("facade", 15, 21, 3, 3, True); spire("spire", 26); bridge(); ridge("ridge_a", 1.3); ridge("ridge_b", 8.8)
t = tower(); A, B = (1.9, (.4, .2, 1)), (4.6, (-.2, .3, 1))
broken(t, "tower_stump", (*A, True)); broken(t, "tower_mid", (*A, False), (*B, True)); broken(t, "tower_crown", (*B, False))
crystal("crystal", .55, 2.0); c = core(); A, B = (2.3, (.12, 0, 1)), (4.3, (1, 0, .2))
broken(c, "core_foot", (*A, True)); broken(c, "core_left", (*A, False), (*B, True)); broken(c, "core_right", (*A, False), (*B, False))
crystal("heart", .8, 2.7); ruin("ruin", 4.8); font(); rubble_pile("rubble_a"); rubble_pile("rubble_b"); stairs(); plinth()
objs = [o for o in bpy.data.objects]
for o in objs: o.select_set(True)
out = os.path.abspath(f"{ROOT}/assets/stage/kit.glb"); os.makedirs(os.path.dirname(out), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_materials="EXPORT", export_animations=False)
print("KIT", len(objs), "pieces", sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs), "tris", os.path.getsize(out) // 1024, "KB")
if len(sys.argv) > 1:
    sys.path.insert(0, "/tmp/w"); from bl import light, render
    x = 0
    for name in ("wall_low_a", "wall_low_b", "wall_high_a", "wall_high_b", "arch_side", "column", "column_broken", "tower", "core", "ruin", "font", "rubble_a", "plinth", "arch_grand", "nave", "facade", "spire"):
        o = bpy.data.objects[name]; w = o.dimensions.x; o.location.x = x + w / 2; x += w + 1.2
    for n in ("ridge_a", "ridge_b", "bridge", "stairs", "wall_low_c", "wall_high_c", "crystal", "heart", "rubble_b"): bpy.data.objects[n].hide_render = True
    light(); render("/tmp/w/kit1.jpg", [((29, -34, 9), (29, 0, 3), 24)], (1800, 520), 8); render("/tmp/w/kit2.jpg", [((x - 40, -60, 14), (x - 40, 0, 9), 26)], (1800, 700), 8)
