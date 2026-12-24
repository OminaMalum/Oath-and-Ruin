extends SceneTree
## Retargets the Quaternius animation libraries (CC0) onto each figure and
## writes assets/figures/<name>.clips.res. Run after figures.py:
##   godot --headless --path . -s tools/bake_clips.gd -- /folder/with/UAL1_and_UAL2
## Works in world space, bone by bone, so small rest pose differences between
## the mannequin and our figures (head, feet) do not tilt the result.

const FPS := 30.0
const LOOPS: Array[String] = ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Sword_Idle", "Idle_Shield_Loop",
	"Spell_Simple_Idle_Loop", "Zombie_Idle_Loop", "Zombie_Walk_Fwd_Loop", "Walk_Formal_Loop", "Idle_Lantern_Loop", "Pistol_Idle_Loop"]
const ONCE: Array[String] = ["Death01", "Hit_Chest", "Roll", "Shield_Dash", "Shield_OneShot", "Sword_Attack", "Sword_Regular_A",
	"Sword_Regular_B", "Sword_Regular_C", "Sword_Regular_A_Rec", "Sword_Regular_B_Rec", "Sword_Dash", "Spell_Simple_Shoot", "Spell_Simple_Enter", "OverhandThrow",
	"Chest_Open", "Yes", "Punch_Cross", "Idle_No_Loop", "Pistol_Aim_Neutral"]


func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	var sources: Array[Node] = []
	for f: String in ["UAL1_Standard.glb", "UAL2_Standard.glb"]:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		assert(doc.append_from_file(from.path_join(f), st) == OK)
		sources.append(doc.generate_scene(st))
	var only := OS.get_cmdline_user_args().slice(1)
	for name: String in ["oathwarden", "ruinscribe", "thornwright", "lanternkeeper", "ashrunner", "chainbound", "soldier", "acolyte", "colossus"]:
		if only.is_empty() or name in only:
			_bake(name, sources)
	quit()


func _bake(name: String, sources: Array[Node]) -> void:
	var fig: Node = (load("res://assets/figures/%s.glb" % name) as PackedScene).instantiate()
	var to: Skeleton3D = fig.find_children("*", "Skeleton3D")[0]
	var lib := AnimationLibrary.new()
	for src in sources:
		var sk: Skeleton3D = src.find_children("*", "Skeleton3D")[0]
		var ap: AnimationPlayer = src.find_children("*", "AnimationPlayer")[0]
		for clip in ap.get_animation_list():
			if clip in LOOPS or clip in ONCE:
				lib.add_animation(clip, _retarget(ap.get_animation(clip), sk, to, clip in LOOPS))
	ResourceSaver.save(lib, "res://assets/figures/%s.clips.res" % name, ResourceSaver.FLAG_COMPRESS)
	print("BAKED ", name, " ", lib.get_animation_list().size(), " clips")
	fig.free()


func _retarget(a: Animation, sk: Skeleton3D, to: Skeleton3D, loop: bool) -> Animation:
	var out := Animation.new()
	out.length = a.length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	for t in a.get_track_count():
		var bone := sk.find_bone(a.track_get_path(t).get_concatenated_subnames())
		if bone >= 0:
			if not tracks.has(bone):
				tracks[bone] = {}
			tracks[bone][a.track_get_type(t)] = t
	var pairs := []
	for i in to.get_bone_count():
		var n := to.get_bone_name(i)
		var j := sk.find_bone(n)
		if j >= 0 and not n.contains("leaf"):
			var tr := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(tr, "Skeleton3D:%s" % n)
			pairs.append([i, j, tr, n])
	var hips := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hips, "Skeleton3D:pelvis")
	var src_hip := sk.get_bone_global_rest(sk.find_bone("pelvis")).origin
	var dst_hip := to.get_bone_global_rest(to.find_bone("pelvis")).origin
	var scale := dst_hip.y / src_hip.y
	var frames := maxi(2, int(ceil(a.length * FPS)) + 1)
	for f in frames:
		var time := minf(f / FPS, a.length)
		var world := []
		for b in sk.get_bone_count():
			var r := sk.get_bone_rest(b)
			var pos := r.origin
			var rot := r.basis.get_rotation_quaternion()
			if tracks.has(b):
				if tracks[b].has(Animation.TYPE_POSITION_3D):
					pos = a.position_track_interpolate(tracks[b][Animation.TYPE_POSITION_3D], time)
				if tracks[b].has(Animation.TYPE_ROTATION_3D):
					rot = a.rotation_track_interpolate(tracks[b][Animation.TYPE_ROTATION_3D], time)
			var local := Transform3D(Basis(rot), pos)
			var p := sk.get_bone_parent(b)
			world.append(world[p] * local if p >= 0 else local)
		var placed := {}
		for pair: Array in pairs:
			var i: int = pair[0]
			var delta: Quaternion = (world[pair[1]] as Transform3D).basis.get_rotation_quaternion() * sk.get_bone_global_rest(pair[1]).basis.get_rotation_quaternion().inverse()
			var g: Quaternion = delta * to.get_bone_global_rest(i).basis.get_rotation_quaternion()
			placed[i] = g
			var p := to.get_bone_parent(i)
			var pg: Quaternion = placed.get(p, to.get_bone_global_rest(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY)
			out.rotation_track_insert_key(pair[2], time, (pg.inverse() * g).normalized())
			if pair[3] == "pelvis":
				var gp: Vector3 = dst_hip + ((world[pair[1]] as Transform3D).origin - src_hip) * scale
				var parent := to.get_bone_global_rest(p)
				out.position_track_insert_key(hips, time, parent.affine_inverse() * gp)
	out.optimize(0.01, 0.01, 3)
	return out
