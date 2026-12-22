"""Gathers the plants, rocks and props we use from the Quaternius packs (CC0)
into assets/stage/nature.glb: meshes and material names only, no textures."""
import bpy, glob, os, sys
PACKS = os.environ.get("PACKS", "/tmp/q/x")
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
WANT = """CommonTree_1 CommonTree_3 CommonTree_5 TwistedTree_1 TwistedTree_4 Pine_1 Pine_3 DeadTree_2 Bush_Common Fern_1 Grass_Common_Tall
Grass_Common_Short Grass_Wispy_Tall Plant_1 Plant_7 Flower_3_Group Flower_4_Group Rock_Medium_1 Rock_Medium_2 Rock_Medium_3 Mushroom_Common Pebble_Round_2 Pebble_Square_3
Prop_Vine1 Prop_Vine4 Prop_Vine6 Barrel Crate_Wooden Banner_1 Torch_Metal Lantern_Wall Stall_Empty WeaponStand Prop_Wagon""".split()
bpy.ops.wm.read_factory_settings(use_empty=True)
for name in WANT:
    path = [p for p in glob.glob(PACKS + "/**/" + name + ".gltf", recursive=True)][0]
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]; ms = [o for o in new if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if len(ms) > 1: bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o = ms[0]; o.name = name; o.data.name = name
    for e in [e for e in bpy.data.objects if e not in before and e.type != "MESH"]: bpy.data.objects.remove(e)
    print("PIECE", name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris", [round(v, 2) for v in o.dimensions], [m.name for m in o.data.materials], [(a.name) for a in o.data.color_attributes])
for im in list(bpy.data.images): bpy.data.images.remove(im)
bpy.ops.object.select_all(action="SELECT")
out = os.path.abspath(ROOT + "/assets/stage/nature.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_materials="EXPORT", export_image_format="NONE", export_animations=False)
print("NATURE", os.path.getsize(out) // 1024, "KB")
