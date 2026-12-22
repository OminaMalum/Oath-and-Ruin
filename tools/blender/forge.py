"""Shared helpers for building PactFall figures on the Quaternius rig (CC0).

Every figure faces -Y in Blender (+Z in Godot) and stands in a T pose. Gear is
built in place around the body, then tied to bones: hard pieces to one bone,
cloth to its own chains, which the game swings with a spring simulator.
"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix, noise
import bake

PACKS = os.environ.get("PACKS", "/tmp/q/x")
OUTFIT = PACKS + "/O/Exports/glTF (Godot-Unreal)/"
BODY = PACKS + "/B/Base Characters/Godot - UE/"
HAIR = PACKS + "/B/Hairstyles/Origin at 0/glTF (Godot)/"

COLORS = {  # base colour, metallic, roughness, emission strength
    "steel": ((.62, .65, .70), .85, .38, 0), "darksteel": ((.27, .29, .34), .7, .45, 0),
    "gold": ((.80, .62, .32), .85, .34, 0), "leather": ((.38, .23, .14), 0, .7, 0),
    "darkleather": ((.20, .14, .11), 0, .7, 0), "wood": ((.40, .27, .17), 0, .75, 0),
    "mail": ((.34, .35, .38), .75, .5, 0), "plume": ((1, 1, 1), 0, .9, 0), "fur": ((.28, .24, .19), 0, 1, 0),
    "team": ((1, 1, 1), 0, .85, 0), "cloth": ((.9, .9, .9), 0, .9, 0),
    "ivory": ((.80, .74, .62), 0, .85, 0), "page": ((.85, .77, .60), 0, .9, 0),
    "enamel": ((1, 1, 1), .35, .42, 0), "glow": ((1, 1, 1), 0, .5, 3), "stone": ((.55, .54, .52), 0, .9, 0),
    "moss": ((.27, .34, .13), 0, 1, 0), "void": ((.01, .01, .014), 0, 1, 0),
    "bone": ((.72, .64, .50), 0, .75, 0), "rope": ((.46, .37, .23), 0, .9, 0), "string": ((.85, .8, .65), 0, .8, 0),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def bring(path, drop=()):
    """Import a glTF; returns (armature, meshes)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path, bone_heuristic="BLENDER")
    new = [o for o in bpy.data.objects if o not in before]
    arm = next((o for o in new if o.type == "ARMATURE"), None)
    meshes = []
    for o in new:
        if o.type == "MESH":
            if o.name.startswith("Icosphere") or any(d in o.name for d in drop):
                bpy.data.objects.remove(o)
            else:
                meshes.append(o)
    return arm, meshes


def material(name, color=None):
    if color:  # each dye is its own material; the game reads the part before the dot
        name += ".%02x%02x%02x" % tuple(int(v * 255) for v in color)
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    c, metal, rough, glow = COLORS[name.split(".")[0]]
    c = tuple(v ** 2.2 for v in (color or c))  # the table is in screen colours, Blender wants linear
    b.inputs["Base Color"].default_value = (*c, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if glow:
        b.inputs["Emission Color"].default_value = (*c, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


class Figure:
    def __init__(self, arm, meshes, name):
        self.boots = None  # (height, r, g, b): tint for the body below that height
        self.arm, self.meshes, self.name = arm, list(meshes), name
        arm.name = "Armature"
        self.gear = []

    def at(self, bone):
        return self.arm.matrix_world @ self.arm.data.bones[bone].head_local

    # --- mesh makers -------------------------------------------------------
    def add(self, me, mat, bone=None, thick=0, bevel=0, smooth=35, sub=0, weights=None, color=None, name="gear"):
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        o.data.materials.append(material(mat, color))
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        if thick:
            s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = thick; s.offset = 1; s.use_even_offset = True
        if bevel:
            b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 2; b.limit_method = "ANGLE"; b.angle_limit = math.radians(38)
        if sub:
            s = o.modifiers.new("u", "SUBSURF"); s.levels = sub; s.render_levels = sub
        was = [(p.center.copy(), p.normal.copy()) for p in me.polygons] if thick else []
        for m in list(o.modifiers):
            kind = m.type; bpy.ops.object.modifier_apply(modifier=m.name)
            if kind == "SOLIDIFY":
                # Remember which side nobody sees, so it takes no room in the atlas.
                at = o.data.attributes.new("inner", "INT", "FACE"); n = len(was); ps = o.data.polygons
                for i, (c, d) in enumerate(was):
                    a, b = (ps[i].center - c).dot(d), (ps[i + n].center - c).dot(d)
                    at.data[i if a < b else i + n].value = 1
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth))
        o.select_set(False)
        if weights:
            weights(o)
        elif bone:
            g = o.vertex_groups.new(name=bone)
            g.add(range(len(o.data.vertices)), 1.0, "REPLACE")
        self.gear.append(o)
        return o

    def loft(self, rings, mat, bone=None, seg=20, axis="z", arc=(0, 360), caps=True, **kw):
        """Skin a tube through rings of (along, u, v, ru, rv[, ridge, square]).
        For axis z the ring lies in x and y; for axis x (arms) in y and z."""
        me = bpy.data.meshes.new("loft")
        bm = bmesh.new()
        full = abs(arc[1] - arc[0]) >= 359.9
        n = seg if full else seg + 1
        rows = []
        for r in rings:
            along, u, v, ru, rv = r[:5]
            ridge = r[5] if len(r) > 5 else 0
            sq = r[6] if len(r) > 6 else 1.0
            row = []
            for i in range(n):
                a = math.radians(arc[0] + (arc[1] - arc[0]) * i / seg)
                ca, sa = math.cos(a), math.sin(a)
                ca = math.copysign(abs(ca) ** sq, ca); sa = math.copysign(abs(sa) ** sq, sa)
                x, y = u + ru * ca, v + rv * sa
                if ridge and sa < 0:
                    y -= ridge * max(0, 1 - abs(ca) * 3.2)
                row.append(bm.verts.new({"z": (x, y, along), "x": (along, x, y), "y": (x, along, y)}[axis]))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for i in range(n if full else n - 1):
                j = (i + 1) % n
                bm.faces.new((a[i], a[j], b[j], b[i]))
        if full and caps:
            bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        return self.add(me, mat, bone, **kw)

    def box(self, center, size, mat, bone=None, rot=None, taper=1.0, **kw):
        me = bpy.data.meshes.new("box"); bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            t = taper if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * size[0] * t, v.co.y * size[1] * t, v.co.z * size[2]))
        M = Matrix.Translation(center) @ (rot.to_matrix().to_4x4() if rot else Matrix())
        bm.transform(M); bm.to_mesh(me); bm.free()
        kw.setdefault("bevel", min(size) * .12)
        return self.add(me, mat, bone, **kw)

    def prism(self, outline, depth, mat, bone=None, M=None, **kw):
        """Extrude a flat outline (x, z) by depth along y."""
        me = bpy.data.meshes.new("prism"); bm = bmesh.new()
        f = bm.faces.new([bm.verts.new((x, -depth / 2, z)) for x, z in outline])
        r = bmesh.ops.extrude_face_region(bm, geom=[f])
        bmesh.ops.translate(bm, vec=(0, depth, 0), verts=[v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if M: bm.transform(M)
        bm.to_mesh(me); bm.free()
        return self.add(me, mat, bone, **kw)

    def tube(self, points, radii, mat, bone=None, seg=8, **kw):
        me = bpy.data.meshes.new("tube"); bm = bmesh.new()
        pts = [Vector(p) for p in points]
        rows = []; up = Vector((.13, .2, .97))
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = d.cross(up).normalized() if abs(d.dot(up)) < .98 else d.cross(Vector((1, 0, 0))).normalized()
            b = d.cross(a)
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rows.append([bm.verts.new(p + (a * math.cos(t) + b * math.sin(t)) * r) for t in [k / seg * math.tau for k in range(seg)]])
        for r0, r1 in zip(rows, rows[1:]):
            for i in range(seg):
                bm.faces.new((r0[i], r0[(i + 1) % seg], r1[(i + 1) % seg], r1[i]))
        bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        return self.add(me, mat, bone, **kw)

    def gem(self, at, r, h, mat, bone=None, seg=6, **kw):
        return self.loft([(at[2] - h, at[0], at[1], .001, .001), (at[2] - h * .1, at[0], at[1], r, r), (at[2] + h * .25, at[0], at[1], r * .92, r * .92), (at[2] + h, at[0], at[1], .001, .001)],
                         mat, bone, seg=seg, smooth=1, caps=False, **kw)

    def ball(self, at, r, mat, bone=None, scale=(1, 1, 1), sub=2, **kw):
        me = bpy.data.meshes.new("ball"); bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
        bm.transform(Matrix.Translation(at) @ Matrix.Diagonal((*scale, 1)))
        bm.to_mesh(me); bm.free()
        return self.add(me, mat, bone, **kw)

    # --- cloth -------------------------------------------------------------
    def chain(self, name, parent, points):
        """A line of bones for cloth. Points run from the root to the hem."""
        bpy.context.view_layer.objects.active = self.arm
        bpy.ops.object.mode_set(mode="EDIT")
        eb = self.arm.data.edit_bones
        inv = self.arm.matrix_world.inverted()
        last = eb[parent]; names = []
        for i in range(len(points) - 1):
            b = eb.new(f"{name}_{i}")
            b.head = inv @ Vector(points[i]); b.tail = inv @ Vector(points[i + 1])
            b.parent = last; last = b; names.append(b.name)
        bpy.ops.object.mode_set(mode="OBJECT")
        return names

    def sheet(self, columns, mat, name, parent, thick=.012, rows=10, links=4, folds=.012, hem=0.0, trim=None, across=5, color=None, trim_color=None, border=False, etch="", band=.05):
        """Cloth hung between columns. Each column is a polyline (top to hem) and
        gets its own chain of `links` bones."""
        def along(line, t):
            pts = [Vector(p) for p in line]
            k = t * (len(pts) - 1); i = min(int(k), len(pts) - 2)
            return pts[i].lerp(pts[i + 1], k - i)
        chains = [self.chain(f"{name}{c}", parent, [along(col, i / links) for i in range(links + 1)]) for c, col in enumerate(columns)]
        me = bpy.data.meshes.new(name); bm = bmesh.new()
        nx = (len(columns) - 1) * across + 1
        info = []; grid = []
        rnd = random.Random(name)
        ragged = [rnd.uniform(-hem, hem) for _ in range(nx)]
        for r in range(rows + 1):
            t = r / (rows - 1) * .965 if r < rows else 1.0; line = []  # a thin last row for the hem
            for i in range(nx):
                k = i / across; c = min(int(k), len(columns) - 2); f = k - c
                s = f * f * (3 - 2 * f) * .35 + f * .65
                tt = min(1, t * (1 + ragged[i]))
                p = along(columns[c], tt).lerp(along(columns[c + 1], tt), s)
                wave = math.sin(i * math.pi / across * 2 + 1) * folds * (0.25 + t)
                p = p + Vector((0, wave, 0))
                v = bm.verts.new(p); line.append(v); info.append((c, f, tt))
            grid.append(line)
        spots = {}
        for r in range(rows):
            for i in range(nx - 1):
                spots[bm.faces.new((grid[r][i], grid[r][i + 1], grid[r + 1][i + 1], grid[r + 1][i]))] = ((i, r), (i + 1, r), (i + 1, r + 1), (i, r + 1))
        bm.normal_update()
        if sum(f.normal.dot(f.calc_center_median() - Vector((0, .02, f.calc_center_median().z))) for f in bm.faces) < 0:
            flip = True
        else: flip = False
        # The embroidery starts where the coloured edge ends.
        if etch: globals()["border"](bm, spots, [[v.co.copy() for v in line] for line in grid], etch, band, False)
        if flip: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.verts.index_update(); bm.to_mesh(me); bm.free()

        def weigh(o):
            names = {}
            for ch in chains:
                for b in ch: names[b] = o.vertex_groups.new(name=b)
            src = len(info)
            for v in o.data.vertices:
                c, f, t = info[v.index % src]
                k = max(0.0, t * links - .5); i = min(int(k), links - 1); g = k - i
                for ch, w in ((c, 1 - f), (c + 1, f)):
                    if w <= 0: continue
                    names[chains[ch][i]].add([v.index], w * (1 - g) if i + 1 < links else w, "ADD")
                    if i + 1 < links: names[chains[ch][i + 1]].add([v.index], w * g, "ADD")
        o = self.add(me, mat, weights=weigh, thick=thick, smooth=60, name=name, color=color)
        if trim:
            # The hem and side edges in a second colour, on the same mesh.
            o.data.materials.append(material(trim, trim_color))
            src = len(info)
            for p in o.data.polygons:
                ts = [info[v % src] for v in p.vertices]
                edge = [c + f for c, f, _ in ts]
                if min(t for _, _, t in ts) >= .92 and all(v % src >= rows * nx - nx for v in p.vertices):
                    p.material_index = 1
                if border and (max(edge) <= 1 / across + .01 or min(edge) >= len(columns) - 1 - 1 / across - .01):
                    p.material_index = 1
        return o

    def stitch(self, o, cloth, lift=.006):
        """Sews something onto cloth: it lies on the surface and moves with it."""
        from mathutils.kdtree import KDTree
        src = cloth.data.vertices
        tree = KDTree(len(src))
        for v in src: tree.insert(v.co, v.index)
        tree.balance(); o.vertex_groups.clear()
        names = {g.index: g.name for g in cloth.vertex_groups}
        for v in o.data.vertices:
            near = tree.find_n(v.co, 1); total = sum(1 / (d + 1e-4) for _, _, d in near)
            for _, i, d in near:
                k = 1 / (d + 1e-4) / total
                for g in src[i].groups:
                    n = names[g.group]
                    (o.vertex_groups.get(n) or o.vertex_groups.new(name=n)).add([v.index], g.weight * k, "ADD")

    def plate(self, fn, mat, bone=None, nu=16, nv=8, rim=None, edges="b", rim_r=.006, thick=.007, closed=False, etch="", band=.036, **kw):
        """A shaped sheet of metal. fn(u, v) gives the surface for u and v from 0
        to 1; v runs from the top edge down. `rim` rolls a tube along the edges
        named in `edges`: t(op), b(ottom), l(eft), r(ight). `etch` runs a vine
        of width `band` beside the same edges."""
        me = bpy.data.meshes.new("plate"); bm = bmesh.new()
        n = nu if closed else nu + 1
        at = lambda i, j: Vector(fn(i / nu, j / nv))
        rows = [[bm.verts.new(at(i, j)) for i in range(n)] for j in range(nv + 1)]
        mid = sum((v.co for r in rows for v in r), Vector()) / (n * (nv + 1))
        spots = {}
        for j, (a, b) in enumerate(zip(rows, rows[1:])):
            for i in range(nu if closed else n - 1):
                k = (i + 1) % n
                f = bm.faces.new((a[i], a[k], b[k], b[i])); spots[f] = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
        if etch: border(bm, spots, [[at(i, j) for i in range(nu + 1)] for j in range(nv + 1)], etch, band, closed)
        bm.normal_update()
        # Turn the sheet so its outside looks away from what it covers.
        inner = kw.pop("inner", None)
        inner = Vector(inner) if inner else mid
        if sum((f.calc_center_median() - inner).dot(f.normal) for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        weights = kw.get("weights")
        o = self.add(me, mat, bone, thick=thick, **kw)
        if rim:
            lines = {"t": [(i / nu, 0) for i in range(nu + 1)], "b": [(i / nu, 1) for i in range(nu + 1)], "l": [(0, j / nv) for j in range(nv + 1)], "r": [(1, j / nv) for j in range(nv + 1)]}
            for e in edges:
                self.tube([Vector(fn(*q)) + (Vector(fn(*q)) - inner).normalized() * thick * .5 for q in lines[e]], rim_r, rim, bone, seg=6, weights=weights)
        return o

    def shell(self, rings, mat, bone=None, axis="z", nu=28, nv=12, arc=None, **kw):
        """A plate that wraps right round a limb through the same rings as
        loft(), but swelling smoothly from one to the next."""
        R = [tuple(q[:5]) + ((q[5],) if len(q) > 5 else (0,)) for q in rings]
        def fn(u, v):
            k = v * (len(R) - 1); i = min(int(k), len(R) - 2); t = k - i
            p0, p1, p2, p3 = (R[max(0, min(len(R) - 1, i + o))] for o in (-1, 0, 1, 2))
            al, cu, cv, ru, rv, ridge = (.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(p0, p1, p2, p3))
            al = p1[0] + (p2[0] - p1[0]) * t
            a = math.radians(arc[0] + (arc[1] - arc[0]) * u) if arc else u * math.tau; ca, sa = math.cos(a), math.sin(a)
            x, y = cu + ru * ca, cv + rv * sa
            if ridge and sa < 0: y -= ridge * max(0, 1 - abs(ca) * 2.6) ** 1.3
            return {"z": (x, y, al), "x": (al, x, y), "y": (x, al, y)}[axis]
        c = Vector((0, 0, 0))
        for q in R: c += Vector({"z": (q[1], q[2], q[0]), "x": (q[0], q[1], q[2]), "y": (q[1], q[0], q[2])}[axis]) / len(R)
        kw.setdefault("inner", c)
        return self.plate(fn, mat, bone, nu=nu, nv=nv, closed=not arc, **kw)

    def rivets(self, points, r, mat, bone=None, **kw):
        for q in points: self.ball(q, r, mat, bone, sub=1, smooth=80, **kw)

    def emblem(self, o, x, z, r, side=1):
        """Lays the PactFall mark on whatever faces the camera: side 1 behind
        the figure, -1 before it."""
        fresh = "Mark" not in o.data.uv_layers
        uv = (o.data.uv_layers.get("Mark") or o.data.uv_layers.new(name="Mark")).data
        inner = o.data.attributes.get("inner")
        for p in o.data.polygons:
            ok = p.normal.y * side > .15 and not (inner and inner.data[p.index].value)
            for li in p.loop_indices:
                c = o.data.vertices[o.data.loops[li].vertex_index].co
                if ok: uv[li].uv = ((c.x - x) * -side / (2 * r) + .5, (c.z - z) / (2 * r) + .5)
                elif fresh: uv[li].uv = (9, 9)

    # --- finish ------------------------------------------------------------
    def paint(self, o, seed=0):
        """Hand painted look: light on edges, dark in creases, a soft gradient."""
        me = o.data
        n = len(me.vertices); curve = [0.0] * n; cnt = [0] * n
        co = [v.co.copy() for v in me.vertices]; no = [v.normal.copy() for v in me.vertices]
        for e in me.edges:
            a, b = e.vertices; d = co[b] - co[a]; l = d.length
            if l < 1e-6: continue
            d /= l
            curve[a] -= no[a].dot(d); curve[b] += no[b].dot(d); cnt[a] += 1; cnt[b] += 1
        zs = [c.z for c in co]; lo, hi = min(zs), max(zs)
        soft = o.get("part", "Gear") == "Gear" and me.materials[0].name.split(".")[0] in ("cloth", "team", "ivory", "leather", "darkleather", "fur")
        col = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        me.color_attributes.active_color = col
        dip = o.get("dip")
        for i in range(n):
            c = curve[i] / max(cnt[i], 1)
            g = (co[i].z - lo) / max(hi - lo, .001)
            s = .84 + .14 * g + max(-.10, min(.10, c * .4)) + .06 * noise.noise(co[i] * 11 + Vector((seed, 0, 0)))
            s = max(.25, min(1.25, s))
            # The road climbs up anything soft that hangs near it.
            mud = max(0.0, 1 - max(0.0, co[i].z) / .42) ** 1.5 * (.75 + .5 * noise.noise(co[i] * 9)) if soft else 0
            r, gr, b = s * (1 - .30 * mud), s * (1 - .42 * mud), s * (1.03 - .05 * g) * (1 - .56 * mud)
            if dip:  # dyed darker toward the hem
                k = max(0.0, min(1.0, (dip[1] - co[i].z + .05 * noise.noise(co[i] * 7)) / (dip[1] - dip[0]))); k = k * k * (3 - 2 * k)
                r, gr, b = [q * (1 - k + k * w) for q, w in zip((r, gr, b), dip[2:])]
            col.data[i].color = (r, gr, b, 1)

    def unwrap(self, o):
        """UVs in metres, laid on from the three sides, for the game's surfaces."""
        me = o.data
        if "Tile" in me.uv_layers: return
        uv = me.uv_layers.new(name="Tile")
        for p in me.polygons:
            n = p.normal; ax = max(range(3), key=lambda k: abs(n[k])); a, b = [(1, 2), (0, 2), (0, 1)][ax]
            for li in p.loop_indices:
                c = me.vertices[me.loops[li].vertex_index].co
                uv.data[li].uv = (c[a], c[b])

    def finish(self, path, baked=2048):
        for i, o in enumerate(self.gear):
            self.paint(o, i)
            self.unwrap(o)
        for o in self.meshes:
            if o.data.shape_keys: o.shape_key_clear()
            a = o.data.color_attributes
            while len(a): a.remove(a[0])
        # Join the gear by material count: one mesh for all gear, one per body part set.
        def join(objs, name):
            objs = [o for o in objs if o]
            if not objs: return None
            bpy.ops.object.select_all(action="DESELECT")
            for o in objs: o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            if len(objs) > 1: bpy.ops.object.join()
            objs[0].name = name; objs[0].data.name = name
            return objs[0]
        held = {}
        for o in self.gear:
            held.setdefault(o.get("part", "Gear"), []).append(o)
        parts = [join(v, k) for k, v in held.items()]
        for o in parts:
            o.parent = self.arm
            m = o.modifiers.new("Armature", "ARMATURE"); m.object = self.arm
        for o in self.meshes:
            o.parent = self.arm
            for m in o.modifiers:
                if m.type == "ARMATURE": m.object = self.arm
        body = join(self.meshes, "Body")
        if body and self.boots: body["boots"] = self.boots
        if baked:
            for o in parts: bake.layers(o)
            bake.lower_arms(self.arm, 50)
            bake.atlas(parts)
            bake.bake(parts, body, os.path.splitext(path)[0], baked)
            bake.lower_arms(self.arm, 0)
        bpy.ops.object.select_all(action="DESELECT")
        for o in [self.arm, body, *parts]:
            if o: o.select_set(True)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_animations=False, export_yup=True,
            export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_image_format="JPEG", export_jpeg_quality=88,
            export_tangents=False, export_def_bones=False, export_rest_position_armature=True)
        tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in [body, *parts] if o)
        print("FORGED", os.path.basename(path), tris, "tris", os.path.getsize(path) // 1024, "KB")


def border(bm, spots, grid, edges, band, closed):
    """Writes the Etch layer: u runs along the nearest edge, v away from it."""
    uv = bm.loops.layers.uv.new("Etch")
    nj, ni = len(grid) - 1, len(grid[0]) - 1
    def run(pts):
        out = [0.0]
        for a, b in zip(pts, pts[1:]): out.append(out[-1] + (b - a).length)
        return out
    across = [run([grid[j][i] for i in range(ni + 1)]) for j in range(nj + 1)]
    down = [run([grid[j][i] for j in range(nj + 1)]) for i in range(ni + 1)]
    away = {"t": lambda i, j: down[i][j], "b": lambda i, j: down[i][-1] - down[i][j], "l": lambda i, j: across[j][i], "r": lambda i, j: across[j][-1] - across[j][i]}
    line = {"t": lambda i, j: across[0][i], "b": lambda i, j: across[-1][i], "l": lambda i, j: down[0][j], "r": lambda i, j: down[-1][j]}
    rep = band * 2
    fit = {}
    for e in "tblr":
        full = {"t": across[0][-1], "b": across[-1][-1], "l": down[0][-1], "r": down[-1][-1]}[e]
        fit[e] = max(1, round(full / rep)) / max(full, 1e-6)
    for f, spot in spots.items():
        e = min(edges, key=lambda e: sum(away[e](*q) for q in spot))
        for loop, q in zip(f.loops, spot): loop[uv].uv = (line[e](*q) * fit[e], away[e](*q) / band)


def cut_head(meshes, neck_z):
    """Keep only the head of a full base body (its clothes cover the rest)."""
    for o in meshes:
        if "uperhero" in o.name or "uperHero" in o.name:
            bm = bmesh.new(); bm.from_mesh(o.data)
            mw = o.matrix_world
            gone = [v for v in bm.verts if (mw @ v.co).z < neck_z or abs((mw @ v.co).x) > .2]
            bmesh.ops.delete(bm, geom=gone, context="VERTS")
            bm.to_mesh(o.data); bm.free()


def shrink_images(limit):
    for im in bpy.data.images:
        if im.size[0] > limit:
            im.scale(limit, limit)


def recolor(image_name, fn):
    """Repaint a texture with fn(rgb array 0..1) -> rgb array."""
    import numpy as np
    for im in bpy.data.images:
        if image_name in im.name:
            n = im.size[0] * im.size[1] * 4
            a = np.empty(n, dtype=np.float32); im.pixels.foreach_get(a)
            a = a.reshape(-1, 4); a[:, :3] = np.clip(fn(a[:, :3]), 0, 1)
            im.pixels.foreach_set(a.ravel()); im.update(); im.pack()
