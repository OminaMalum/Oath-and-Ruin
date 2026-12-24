"""The iron-bound doors the Oathwarden calls out of the floor, into assets/stage/doors.glb.
Both faces are dressed. Width runs along X, the ground is at z = 0.
Vertex colour: R painted shade, G what it is made of (0 oak, .5 iron, 1 stone), B light."""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix, noise

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OAK, IRON, STONE = 0.0, .5, 1.0


class Door:
    def __init__(self, name):
        self.name, self.parts, self.rnd = name, [], random.Random(name)

    def add(self, bm, what, light=0.0, shade=1.0, bevel=0.0):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel:
            sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .6]
            bmesh.ops.bevel(bm, geom=sharp, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new("p", me); bpy.context.collection.objects.link(o)
        self.parts.append((o, what, light, shade)); return o

    def slab(self, outline, y0, y1, what, **k):
        """A flat shape (x, z) given a thickness."""
        bm = bmesh.new()
        a = [bm.verts.new((x, y0, z)) for x, z in outline]; b = [bm.verts.new((x, y1, z)) for x, z in outline]
        bm.faces.new(a); bm.faces.new(b[::-1]); n = len(a)
        for i in range(n): bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
        return self.add(bm, what, **k)

    def stud(self, x, z, y, r=.034):
        for s in (-1, 1):
            bm = bmesh.new(); top = bm.verts.new((x, s * (y + r * .8), z))
            ring = [bm.verts.new((x + r * math.cos(i * math.tau / 6), s * y, z + r * math.sin(i * math.tau / 6))) for i in range(6)]
            for i in range(6): bm.faces.new((ring[i], ring[(i + 1) % 6], top))
            self.add(bm, IRON, shade=1.25)

    def strap(self, x0, x1, z, thick):
        """A hinge strap that narrows and ends in a leaf."""
        d = 1 if x1 > x0 else -1; l = abs(x1 - x0)
        top = [(0, .080), (l * .74, .040), (l * .79, .034), (l * .835, .066), (l * .885, .072), (l * .93, .050), (l * .955, .018), (l, .004)]
        shape = [(x0 + d * x, z + h) for x, h in top] + [(x0 + d * x, z - h) for x, h in top[::-1]]
        for s in (-1, 1): self.slab(shape, s * thick, s * (thick + .034), IRON, bevel=.008)
        for k in (.10, .34, .58): self.stud(x0 + d * l * k, z, thick + .03)

    def planks(self, x0, x1, n, top, thick=.075, foot=-.5):
        """Boards side by side. `top` gives the height at x; a rough top is a broken one."""
        w = (x1 - x0) / n
        for i in range(n):
            a, b = x0 + i * w + .007, x0 + (i + 1) * w - .007
            t = thick + self.rnd.uniform(-.010, .008); shape = [(a, foot), (b, foot)]
            m = 5
            for j in range(m + 1):
                x = b + (a - b) * j / m; shape.append((x, top(x, True)))
            self.slab(shape, -t, t, OAK, bevel=.009, shade=self.rnd.uniform(.72, 1.12))

    def lock(self, x, z, y, k=1.0):
        """A plate with a keyhole, and light behind it."""
        r = .15 * k
        plate = [(x + dx * r, z + dz * r) for dx, dz in ((-.8, -1.6), (.8, -1.6), (1.05, -.4), (.85, .9), (0, 1.55), (-.85, .9), (-1.05, -.4))]
        hole = [(x + .30 * r * math.cos(a), z + .42 * r + .30 * r * math.sin(a)) for a in [math.radians(-55 + q * 290 / 9) for q in range(10)]]
        hole += [(x - .34 * r, z - .85 * r), (x + .34 * r, z - .85 * r)]
        for s in (-1, 1):
            self.slab(plate, s * y, s * (y + .030), IRON, bevel=.008, shade=1.15)
            self.slab(hole, s * (y + .026), s * (y + .036), IRON, light=1.0)

    def ring(self, x, z, y, r=.12):
        for s in (-1, 1):
            bm = bmesh.new(); rows = []
            for i in range(14):
                a = i * math.tau / 14; c = Vector((x + r * math.sin(a), s * (y + .030), z - r + r * math.cos(a))); out = Vector((math.sin(a), 0, math.cos(a)))
                rows.append([bm.verts.new(c + (out * math.cos(b) + Vector((0, 1, 0)) * math.sin(b)) * .021) for b in (0, math.pi / 2, math.pi, -math.pi / 2)])
            for i in range(14):
                for j in range(4): bm.faces.new((rows[i][j], rows[(i + 1) % 14][j], rows[(i + 1) % 14][(j + 1) % 4], rows[i][(j + 1) % 4]))
            self.add(bm, IRON, shade=1.3)
        self.stud(x, z, y + .01, .05)

    def edge(self, pts, w, thick):
        """An iron band that follows the outside of the door."""
        for a, b in zip(pts, pts[1:]):
            a, b = Vector(a), Vector(b); t = (b - a).normalized(); n = Vector((-t.y, t.x)) * w / 2; t *= .015
            self.slab([tuple(q) for q in (a - t + n, b + t + n, b + t - n, a - t - n)], -thick, thick, IRON, bevel=.012)

    def floor(self, half, n=9):
        """The paving it broke on its way up."""
        for i in range(n):
            s = 1 if i % 2 else -1; x = -half + 2 * half * (i + self.rnd.random()) / n
            bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); r = self.rnd.uniform(.20, .40)
            for v in bm.verts: v.co = Vector((v.co.x * r * 1.3, v.co.y * r, v.co.z * .16)) + Vector([self.rnd.uniform(-.045, .045) for _ in range(3)])
            bm.transform(Matrix.Translation((x, s * self.rnd.uniform(.20, .34), self.rnd.uniform(.03, .12))) @ Matrix.Rotation(s * self.rnd.uniform(.35, .9), 4, "X") @ Matrix.Rotation(self.rnd.uniform(-.6, .6), 4, "Z"))
            self.add(bm, STONE, bevel=.02, shade=self.rnd.uniform(.8, 1.15))

    def finish(self):
        for o, what, light, shade in self.parts:
            me = o.data; col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER"); me.color_attributes.active_color = col
            for p in me.polygons:
                small = p.area < .012 and what != OAK
                for li in p.loop_indices:
                    c = me.vertices[me.loops[li].vertex_index].co
                    s = shade * (.62 + .16 * noise.noise(c * 2.3) + (.22 if small else 0)) * (.55 + .45 * min(1, max(0, c.z + .1) / .8))
                    col.data[li].color = (max(.05, min(1, s)), what, light, 1)
        bpy.ops.object.select_all(action="DESELECT")
        for o, *_ in self.parts: o.select_set(True)
        bpy.context.view_layer.objects.active = self.parts[0][0]; bpy.ops.object.join()
        o = self.parts[0][0]; o.name = o.data.name = self.name
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(25)); return o


def torn(rnd, base, drop):
    """The top of a door that was broken: long splinters, higher on one side."""
    return lambda x, _: base + drop * x + rnd.uniform(-.17, .17)


bpy.ops.wm.read_factory_settings(use_empty=True)

# A whole door with a pointed head.
d = Door("door_whole"); W, SPRING, PEAK = .60, 1.72, 2.42
arch = lambda x: SPRING + (PEAK - SPRING) * (1 - (abs(x) / W) ** 1.7)
d.planks(-W, W, 5, lambda x, _: arch(x) - .03)
d.edge([(-W, -.4), (-W, SPRING)] + [(x * W, arch(x * W)) for x in (-.93, -.75, -.5, -.25, 0, .25, .5, .75, .93)] + [(W, SPRING), (W, -.4)], .10, .105)
for z in (.42, 1.62): d.strap(-W, W * .72, z, .080)
d.lock(.30, 1.03, .080); d.ring(-.06, 1.24, .085); d.floor(.75); d.finish()

# One that lost its head.
d = Door("door_torn"); d.planks(-W, W, 5, torn(d.rnd, 1.72, .42))
d.edge([(-W, -.4), (-W, 1.40)], .10, .105); d.edge([(W, -.4), (W, 1.86)], .10, .105)
d.strap(W, -W * .72, .42, .080); d.strap(W, -W * .72, 1.34, .080); d.lock(-.27, .90, .080); d.floor(.75); d.finish()

# One leaf, narrow and barred.
d = Door("door_barred"); N = .46; d.planks(-N, N, 4, lambda x, _: 2.02 + .02 * math.sin(x * 40))
d.edge([(-N, -.4), (-N, 2.06), (N, 2.06), (N, -.4)], .10, .105)
for z in (.36, 1.02, 1.70):
    for s in (-1, 1): d.slab([(-N, z - .055), (N, z - .055), (N, z + .055), (-N, z + .055)], s * .080, s * .118, IRON, bevel=.01)
    for x in (-.30, 0, .30): d.stud(x, z, .115)
d.lock(0, 1.36, .080, .85); d.floor(.6); d.finish()

# Threshold: two leaves, sunk to the chest so nobody loses sight of the fight.
d = Door("door_double"); G = 1.12
for s in (-1, 1):
    a, b = sorted((s * .012, s * G)); d.planks(a, b, 4, torn(d.rnd, 1.42 if s < 0 else 1.34, .10))
    d.edge([(s * G, -.4), (s * G, 1.50)], .13, .115)
    for z in (.34, 1.04): d.strap(s * G, s * .16, z, .080)
    d.ring(s * .46, .82, .085, .11)
d.lock(0, .72, .085, 1.25); d.floor(1.25, 13); d.finish()

objs = list(bpy.data.objects)
bpy.ops.object.select_all(action="SELECT")
out = os.path.abspath(ROOT + "/assets/stage/doors.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_materials="NONE", export_animations=False)
print("DOORS", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs}, os.path.getsize(out) // 1024, "KB")
