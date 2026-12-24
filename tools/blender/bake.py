"""Gives a figure's gear its own painted textures. Everything we model is
unwrapped into one atlas, then Cycles looks at the finished figure and writes:

  <name>_mask.png  red: soft shadow where things meet, green: worn edges,
                   blue: ornament (etched metal, embroidery)
  <name>_nrm.png   rounded edges, dents and the relief of the ornament

UV layers while building: Atlas (whole figure), Tile (metres, for the woven and
brushed surfaces), Etch (runs along a border), Mark (the emblem).
"""
import bpy, bmesh, math, os
from mathutils import Vector, Quaternion
from mathutils.bvhtree import BVHTree
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
LAYERS = ("Atlas", "Tile", "Etch", "Mark")
# Strands and rings are too small to deserve a place of their own.
PLAIN = ("plume", "fur", "mail", "void", "glow", "string", "rope")
STRIP = .012


def layers(o):
    """Puts the UV layers in one fixed order; the game reads the first two."""
    me = o.data; n = len(me.loops); kept = {}
    for name in LAYERS:
        a = np.full(n * 2, 9.0, np.float32)
        if name in me.uv_layers: me.uv_layers[name].data.foreach_get("uv", a)
        kept[name] = a
    while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
    for name in LAYERS:
        me.uv_layers.new(name=name).data.foreach_set("uv", kept[name])


def lower_arms(arm, angle):
    """Figures are built with the arms straight out and never seen like that,
    so shadows are baked with the arms hanging."""
    for side, s in (("l", 1), ("r", -1)):
        b = arm.pose.bones["upperarm_" + side]; b.rotation_mode = "QUATERNION"
        rest = b.bone.matrix_local.to_quaternion()
        turn = Quaternion((0, 1, 0), math.radians(angle * s))
        b.rotation_quaternion = rest.inverted() @ turn @ rest
    bpy.context.view_layer.update()


def buried(polygons, tree, reach=.045):
    """Faces nobody can see: every way out of them is blocked close by."""
    out = set()
    ways = [Vector((math.cos(a) * r, math.sin(a) * r, h)) for r, h, n in ((.0, 1, 1), (.6, .8, 5), (.92, .38, 7)) for a in [math.tau * i / n for i in range(n)]]
    for p in polygons:
        n = p.normal; q = n.to_track_quat("Z", "X"); c = p.center + n * .0006
        if all(tree.ray_cast(c, q @ w, reach)[0] is not None for w in ways): out.add(p.index)
    # A limb that bends shows a little of what it hid, so keep the first row in.
    for _ in range(3):
        seen = {v for p in polygons if p.index not in out for v in p.vertices}
        out = {i for i in out if not any(v in seen for v in polygons[i].vertices)}
    return out


def atlas(parts):
    """Unwraps every visible face; the rest share a plain patch in the corner."""
    for o in parts:
        posed = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = posed.to_mesh()
        bm = bmesh.new(); bm.from_mesh(me); lost = buried(me.polygons, BVHTree.FromBMesh(bm)); bm.free(); posed.to_mesh_clear()
        me = o.data; me.uv_layers.active = me.uv_layers["Atlas"]
        inner = me.attributes.get("inner")
        for p in me.polygons:
            kind = me.materials[p.material_index].name.split(".")[0]
            hid = p.index in lost or bool(inner and inner.data[p.index].value)
            p.select = not hid and kind not in PLAIN
            if not p.select:
                for li in p.loop_indices: me.uv_layers["Atlas"].data[li].uv = (.002 if hid else .022, .004)
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.context.scene.tool_settings.mesh_select_mode = (False, False, True)
    kept = [[p.select for p in o.data.polygons] for o in parts]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.0016, area_weight=.3, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    for o, k in zip(parts, kept):
        uv = o.data.uv_layers["Atlas"].data
        for p, s in zip(o.data.polygons, k):
            if s:
                for li in p.loop_indices:
                    u, v = uv[li].uv; uv[li].uv = (u, STRIP + v * (1 - STRIP))


def _shader(dent, relief):
    """The material that is looked at while baking. Returns (material, nodes)."""
    m = bpy.data.materials.new("bake"); m.use_nodes = True
    t = m.node_tree; t.nodes.clear()
    def node(kind, **kw):
        n = t.nodes.new(kind)
        for k, v in kw.items(): setattr(n, k, v)
        return n
    def math_(op, a, b=None, clamp=False):
        n = node("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b)):
            if v is None: continue
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: t.links.new(v, n.inputs[i])
        return n.outputs[0]
    def picture(name, layer, ext):
        uv = node("ShaderNodeUVMap", uv_map=layer)
        im = bpy.data.images.load(f"{HERE}/../art/ornament/{name}.png", check_existing=True); im.colorspace_settings.name = "Non-Color"
        n = node("ShaderNodeTexImage", image=im, extension=ext); t.links.new(uv.outputs[0], n.inputs[0])
        return uv.outputs[0], n.outputs[0]
    uv, vine = picture("vine", "Etch", "REPEAT"); _, mark = picture("mark", "Mark", "CLIP")
    sep = node("ShaderNodeSeparateXYZ"); t.links.new(uv, sep.inputs[0])
    vine = math_("MULTIPLY", vine, math_("LESS_THAN", sep.outputs[1], 1.0))
    orn = math_("MAXIMUM", vine, mark)
    geo = node("ShaderNodeNewGeometry")
    near = node("ShaderNodeAmbientOcclusion", samples=6); near.inputs["Distance"].default_value = .035
    far = node("ShaderNodeAmbientOcclusion", samples=6); far.inputs["Distance"].default_value = .22
    ao = math_("MULTIPLY", math_("POWER", near.outputs["AO"], .6), math_("POWER", far.outputs["AO"], .8))
    soft = node("ShaderNodeBevel", samples=6); soft.inputs["Radius"].default_value = .0065
    dot = node("ShaderNodeVectorMath", operation="DOT_PRODUCT"); t.links.new(soft.outputs[0], dot.inputs[0]); t.links.new(geo.outputs["Normal"], dot.inputs[1])
    edge = math_("MULTIPLY", math_("SUBTRACT", 1.0, dot.outputs["Value"]), 7.0, True)
    # Only edges that stick out get rubbed; the ones in a corner gather dirt.
    edge = math_("MULTIPLY", edge, math_("GREATER_THAN", near.outputs["AO"], .72))
    grit = node("ShaderNodeTexNoise"); grit.inputs["Scale"].default_value = 60; grit.inputs["Detail"].default_value = 4
    obj = node("ShaderNodeTexCoord"); t.links.new(obj.outputs["Object"], grit.inputs["Vector"])
    edge = math_("MULTIPLY", edge, math_("MULTIPLY", math_("SUBTRACT", grit.outputs[0], .30), 3.2, True))
    out = node("ShaderNodeOutputMaterial"); emit = node("ShaderNodeEmission")
    rgb = node("ShaderNodeCombineColor")
    for i, v in enumerate((ao, edge, orn)): t.links.new(v, rgb.inputs[i])
    t.links.new(rgb.outputs[0], emit.inputs[0]); t.links.new(emit.outputs[0], out.inputs[0])
    # Relief: ornament stands proud, armour carries dents.
    lump = node("ShaderNodeTexNoise"); lump.inputs["Scale"].default_value = 16; lump.inputs["Detail"].default_value = 1; t.links.new(obj.outputs["Object"], lump.inputs["Vector"])
    height = math_("ADD", math_("MULTIPLY", orn, relief), math_("MULTIPLY", math_("POWER", lump.outputs[0], 3.0), dent))
    bump = node("ShaderNodeBump"); bump.inputs["Distance"].default_value = .004; bump.inputs["Strength"].default_value = 1.0
    t.links.new(height, bump.inputs["Height"]); t.links.new(soft.outputs[0], bump.inputs["Normal"])
    pbr = node("ShaderNodeBsdfDiffuse"); t.links.new(bump.outputs[0], pbr.inputs["Normal"])
    target = node("ShaderNodeTexImage"); uvn = node("ShaderNodeUVMap", uv_map="Atlas"); t.links.new(uvn.outputs[0], target.inputs[0])
    t.nodes.active = target
    return m, dict(tree=t, out=out, emit=emit, pbr=pbr, target=target)


def bake(parts, body, path, size=2048):
    """Bakes the atlas for `parts`, and soft shadow from the gear onto the body."""
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 10; sc.cycles.use_denoising = False
    sc.render.bake.margin = 6; sc.render.bake.use_clear = False
    hard, soft = _shader(.9, .5), _shader(.0, .35)
    HARD = ("steel", "darksteel", "gold", "enamel")
    kept = [(o, list(o.data.materials)) for o in parts]
    for o, mats in kept:
        for i, m in enumerate(mats): o.data.materials[i] = (hard if m.name.split(".")[0] in HARD else soft)[0]
        o.data.uv_layers.active = o.data.uv_layers["Atlas"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    for kind, blank in (("mask", (1, 0, 0, 1)), ("nrm", (.5, .5, 1, 1))):
        sc.cycles.samples = 10 if kind == "mask" else 4
        im = bpy.data.images.new(kind, size, size, alpha=False); im.colorspace_settings.name = "Non-Color"
        im.pixels.foreach_set(np.tile(np.array(blank, np.float32), size * size))
        for _, n in (hard, soft):
            n["target"].image = im
            n["tree"].links.new(n["emit" if kind == "mask" else "pbr"].outputs[0], n["out"].inputs[0])
        for o in parts:  # what is held casts no shadow on what is worn
            for other in parts: other.hide_render = other is not o
            if body: body.hide_render = not o.name.startswith("Gear")
            bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
            if kind == "mask": bpy.ops.object.bake(type="EMIT")
            else: bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
        a = np.empty(size * size * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(size, size, 4)
        k = int(size * .009); a[:k] = blank
        if kind == "mask": a[:k, :int(size * .012)] = (.42, 0, 0, 1)  # insides lie in shade
        from PIL import Image
        Image.fromarray((np.clip(a[::-1, :, :3], 0, 1) * 255 + .5).astype(np.uint8)).save(f"{path}_{kind}.png")
    for o, mats in kept:
        for i, m in enumerate(mats): o.data.materials[i] = m
    for o in parts: o.hide_render = not o.name.startswith("Gear")
    if body:
        body.hide_render = False; me = body.data; col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER"); me.color_attributes.active_color = col; me.color_attributes.render_color_index = 0; me.color_attributes.active_color_index = 0
        for m in me.materials:
            m.node_tree.nodes.active = None
        sc.world = sc.world or bpy.data.worlds.new("w"); sc.world.light_settings.distance = .16
        bpy.ops.object.select_all(action="DESELECT"); body.select_set(True); bpy.context.view_layer.objects.active = body
        sc.cycles.samples = 32
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
        a = np.empty(len(col.data) * 4, np.float32); col.data.foreach_get("color", a); a = a.reshape(-1, 4)
        a[:, :3] = .30 + .70 * a[:, :3] ** .8; a[:, 3] = 1
        if "boots" in body:  # leather below the knee, whatever the outfit was dyed
            top, *tint = body["boots"]; z = np.array([me.vertices[l.vertex_index].co.z for l in me.loops]); a[z < top, :3] *= tint
        col.data.foreach_set("color", a.ravel())
    for o in parts:
        for n in ("Etch", "Mark"): o.data.uv_layers.remove(o.data.uv_layers[n])
        if "inner" in o.data.attributes: o.data.attributes.remove(o.data.attributes["inner"])
        o.data.uv_layers.active = o.data.uv_layers["Atlas"]; o.data.uv_layers["Atlas"].active_render = True
