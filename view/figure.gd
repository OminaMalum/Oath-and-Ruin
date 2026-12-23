class_name Figure
extends Node3D
## A character on screen: the model, its materials, its animation graph and its
## cloth. Knows nothing about the match; UnitView tells it what to do.

const TEAM: Array[Color] = [Color(0.03, 0.27, 0.30), Color(0.46, 0.06, 0.045), Color(0.30, 0.27, 0.20)]
const GLOW: Array[Color] = [Color(0.25, 0.95, 0.9), Color(1.0, 0.36, 0.16), Color(0.75, 0.6, 1.0)]
const SCALE := {"oathwarden": 1.16, "ruinscribe": 1.1, "thornwright": 1.1, "lanternkeeper": 1.1, "ashrunner": 1.08, "chainbound": 1.12, "soldier": 0.90, "acolyte": 0.84, "colossus": 2.6}
## idle, walk, run and, for champions, the sprint outside a fight.
const GAIT := {
	"oathwarden": ["Stance", "Walk", "Run", "Sprint"],
	"ruinscribe": ["Stance", "Walk", "Run", "Sprint"],
	"thornwright": ["Stance", "Walk", "Run", "Sprint"],
	"lanternkeeper": ["Stance", "Walk", "Run", "Sprint"],
	"ashrunner": ["Stance", "Walk", "Run", "Sprint"],
	"chainbound": ["Stance", "Walk", "Run", "Sprint"],
	"soldier": ["Sword_Idle", "Walk_Loop", "Jog_Fwd_Loop"],
	"acolyte": ["Idle_Loop", "Walk_Formal_Loop", "Jog_Fwd_Loop"],
	"colossus": ["Zombie_Idle_Loop", "Zombie_Walk_Fwd_Loop", "Zombie_Walk_Fwd_Loop"],
}
const RUN_SPEED := 5.2
const SPRINT_SPEED := 7.4
const WALK_SPEED := 1.5
const CLOTH := {
	# stiffness, drag, gravity, joint radius
	"cape": [1.1, 0.34, 1.5, 0.05], "skirt": [3.4, 0.62, 2.2, 0.045], "stole": [1.6, 0.42, 1.4, 0.02],
	"tail": [2.6, 0.45, 0.7, 0.02], "lash": [0.25, 0.22, 3.2, 0.02],
	"tabf": [1.6, 0.42, 1.4, 0.02], "tabb": [1.6, 0.42, 1.4, 0.02],
}
const LEGS: Array[String] = ["pelvis", "thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r"]

var key := ""
var team := 0
var skeleton: Skeleton3D
var posture: Posture
var meshes: Array[MeshInstance3D] = []
var _shades: Array[MeshInstance3D] = []
var _ghost := false
var arrow: MeshInstance3D

var _tree: AnimationTree
var _slot := 0
var _clips: AnimationLibrary
var _cloth: SpringBoneSimulator3D
var _legs_only := 0.0
var _whole := 0.0  ## Seconds a move still owns the legs, even on the run.
var _last_at := Vector3.ZERO
var _dead := false
## The light the free Colossus is bound with.
const PACT := Color(0.62, 0.14, 1.0)
static var _mats := {}


static func make(figure: String, team_id: int, full := true) -> Figure:
	var f := Figure.new()
	f.key = figure
	f.team = team_id
	f._build(full)
	return f


func _build(full: bool) -> void:
	var model: Node3D = (load("res://assets/figures/%s.glb" % key) as PackedScene).instantiate()
	model.rotation.y = PI
	model.scale = Vector3.ONE * SCALE[key]
	add_child(model)
	var plain: ShadeSet = load("res://assets/figures/%s.shade.res" % key)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		meshes.append(m)
		_dress(m)
		if String(m.name).begins_with("Arrow"):
			arrow = m
			m.visible = false
		else:
			_shade(m, plain.bodies.get(String(m.name)))
	if key == "lanternkeeper" and full:
		_light_lantern()
	_clips = load("res://assets/figures/%s.clips.res" % key)
	var own := "res://assets/figures/%s.moves.res" % key
	if ResourceLoader.exists(own):
		var moves: AnimationLibrary = load(own)
		for move in moves.get_animation_list():
			if not _clips.has_animation(move):
				_clips.add_animation(move, moves.get_animation(move))
	if _clips.get_animation("Death01").length < 60.0:
		# The dead stay down: the last pose holds however slow the frames come.
		_clips.get_animation("Death01").length = 60.0
	var player := AnimationPlayer.new()
	skeleton.get_parent().add_child(player)
	player.add_animation_library("", _clips)
	player.root_node = player.get_path_to(skeleton.get_parent())
	_graph(player)
	posture = Posture.new()
	posture.archer = key == "thornwright"
	skeleton.add_child(posture)
	_hang_cloth(full)


func shade(on: bool) -> void:
	for s in _shades:
		s.visible = on


## The body itself casts nothing: a plain stand in with one surface does it, so
## a crowd's shadows cost a few draws and not hundreds.
func _shade(m: MeshInstance3D, body: Mesh) -> void:
	if body == null:
		return
	var s := MeshInstance3D.new()
	s.mesh = body
	s.skin = m.skin
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	s.transform = m.transform
	m.get_parent().add_child(s)
	s.skeleton = s.get_path_to(skeleton)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shades.append(s)


# --- Materials --------------------------------------------------------------

func _dress(m: MeshInstance3D) -> void:
	for i in m.mesh.get_surface_count():
		var src := m.mesh.surface_get_material(i) as BaseMaterial3D
		var id := "%s:%s:%d" % [key, src.resource_name, team]
		if not _mats.has(id):
			_mats[id] = _tune(src.duplicate(), String(src.resource_name).get_slice(".", 0))
		m.set_surface_override_material(i, _mats[id])


## Where each weapon starts and ends, measured along the grip of a hand.
const BLADE := {"oathwarden": [["hand_r", 0.45, 1.74]], "ashrunner": [["hand_r", 0.10, 0.66], ["hand_l", 0.10, 0.66]],
	"ruinscribe": [["hand_r", 0.55, 1.05]], "lanternkeeper": [["hand_r", 0.55, 1.10]]}


## The inner and outer end of a weapon in the world, and the body it turns round.
func blade(i: int) -> Array:
	var b: Array = BLADE[key][i]
	var id := skeleton.find_bone(b[0])
	var turn := Transform3D(skeleton.get_bone_global_rest(id).basis.inverse(), Vector3.ZERO)
	var pose := skeleton.global_transform * skeleton.get_bone_global_pose(id) * turn
	return [pose * Vector3(0, 0, b[1]), pose * Vector3(0, 0, b[2]), global_position]


## A small warm light that swings with the lantern he carries.
func _light_lantern() -> void:
	for m in meshes:
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if not (m.name.begins_with("Weapon") and mat.resource_name.begins_with("glow")):
				continue
			var points: PackedVector3Array = m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			var mid := Vector3.ZERO
			for p in points:
				mid += p / points.size()
			var hand := BoneAttachment3D.new()
			skeleton.add_child(hand)
			hand.bone_name = "hand_r"
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.74, 0.38)
			lamp.light_energy = 1.5
			lamp.omni_range = 4.5
			lamp.position = skeleton.get_bone_global_rest(skeleton.find_bone("hand_r")).affine_inverse() * mid
			hand.add_child(lamp)


func _tune(m: StandardMaterial3D, kind: String) -> Material:
	if key == "colossus" and kind == "stone":
		var body := ShaderMaterial.new()
		body.shader = load("res://view/shaders/colossus.gdshader")
		for pair: Array in [["stone_n", "plaster_n.jpg"], ["brush", "brush.jpg"]]:
			body.set_shader_parameter(pair[0], Stage.tex(pair[1]))
		body.set_shader_parameter("light", PACT if team == 2 else GLOW[team])
		return body
	if key != "colossus" and GEAR.has(kind):
		return _gear(m, kind)
	# A thin rim keeps every figure readable against dark stone.
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.4
	# The body carries its baked shadow in its vertex colours.
	if kind.begins_with("MI_"):
		m.vertex_color_use_as_albedo = true
	match kind:
		"team":
			m.albedo_color = TEAM[team]
			_weave(m)
			_surface(m, "brocade", 2.6)
		"cloth", "ivory":
			_weave(m)
			_surface(m, "cloth", 1.7)
		"plume":
			m.albedo_color = TEAM[team]
			m.roughness = 0.9
			_surface(m, "fur", 2.4)
		"fur":
			m.roughness = 1.0
			_surface(m, "fur", 3.0)
		"mail":
			m.metallic_specular = 0.6
			_surface(m, "mail", 4.0)
		"leather", "darkleather":
			_surface(m, "leather", 2.4)
		"glow":
			m.albedo_color = GLOW[team]
			m.emission_enabled = true
			m.emission = PACT if key == "colossus" and team == 2 else GLOW[team]
			m.emission_energy_multiplier = 2.6 if key != "colossus" else 1.5
			m.rim_enabled = false
		"steel", "darksteel", "gold":
			m.metallic_specular = 0.6
			m.roughness_texture = load("res://assets/figures/brushed.png")
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.roughness = 0.75
			_surface(m, "metal", 1.6)
			m.albedo_color = Color(m.albedo_color * 0.9, 1.0)
		"moss":
			m.albedo_color = Color(0.17, 0.20, 0.07)
			m.normal_enabled = true
			m.normal_texture = Stage.tex("plaster_n.jpg")
			m.normal_scale = 1.2
			m.uv1_scale = Vector3.ONE * 3.0
			m.roughness = 1.0
			m.rim = 0.15
		"void":
			m.rim_enabled = false
	return m


## How each thing a figure wears is made: painted surface, tiles per metre,
## grain, colour of a rubbed edge and how far it is rubbed.
const GEAR := {
	"steel": ["metal", 1.6, 0.5, Color(0.95, 0.95, 0.97), 0.8], "darksteel": ["metal", 1.6, 0.5, Color(0.70, 0.72, 0.78), 0.8],
	"gold": ["metal", 1.6, 0.4, Color(1.0, 0.88, 0.62), 0.7], "enamel": ["metal", 1.2, 0.35, Color(0.80, 0.80, 0.80), 0.9],
	"team": ["brocade", 2.6, 0.7, Color(0.75, 0.75, 0.70), 0.12], "cloth": ["cloth", 1.7, 0.7, Color(0.80, 0.78, 0.72), 0.15],
	"ivory": ["cloth", 1.7, 0.7, Color(1.0, 0.98, 0.90), 0.2], "page": ["cloth", 1.7, 0.4, Color(1.0, 0.98, 0.90), 0.2],
	"leather": ["leather", 2.4, 0.8, Color(0.72, 0.52, 0.36), 0.5], "darkleather": ["leather", 2.4, 0.8, Color(0.50, 0.38, 0.29), 0.5],
	"wood": ["leather", 1.4, 0.5, Color(0.75, 0.58, 0.38), 0.45], "bone": ["leather", 1.2, 0.3, Color(0.95, 0.90, 0.78), 0.4],
	"rope": ["cloth", 6.0, 1.0, Color(0.8, 0.7, 0.5), 0.0], "mail": ["mail", 4.0, 1.0, Color.WHITE, 0.0],
	"plume": ["fur", 2.4, 1.0, Color.WHITE, 0.0], "fur": ["fur", 3.0, 1.0, Color.WHITE, 0.0],
}


func _gear(from: StandardMaterial3D, kind: String) -> ShaderMaterial:
	var g: Array = GEAR[kind]
	var m := ShaderMaterial.new()
	m.shader = load("res://view/shaders/gear.gdshader")
	# The painting averages below white, so the dye is lifted to match.
	var dye := TEAM[team] if kind in ["team", "plume", "enamel"] else from.albedo_color
	if kind == "enamel":
		dye = dye * 1.5
	m.set_shader_parameter("dye", Color(dye * 1.22, 1.0))
	m.set_shader_parameter("side", GLOW[team])
	m.set_shader_parameter("metal", from.metallic)
	m.set_shader_parameter("rough", from.roughness)
	m.set_shader_parameter("surface", load("res://assets/figures/surface_%s.png" % g[0]))
	m.set_shader_parameter("surface_n", load("res://assets/figures/surface_%s_n.png" % g[0]))
	m.set_shader_parameter("tiles", g[1])
	m.set_shader_parameter("grain", g[2])
	m.set_shader_parameter("worn", g[3])
	m.set_shader_parameter("wear", g[4])
	m.set_shader_parameter("mask", load("res://assets/figures/%s_mask.png" % key))
	m.set_shader_parameter("relief", load("res://assets/figures/%s_nrm.png" % key))
	# On cloth the ornament is thread, on armour it is metal.
	m.set_shader_parameter("inlay_metal", 0.72 if from.metallic > 0.2 else 0.12)
	return m


## Lays one of our painted surfaces over a plain colour. Tiles per metre.
func _surface(m: StandardMaterial3D, file: String, tiles: float) -> void:
	m.albedo_texture = load("res://assets/figures/surface_%s.png" % file)
	# The painting averages below white, so the dye is lifted to match.
	m.albedo_color = Color(m.albedo_color * 1.22, 1.0)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/figures/surface_%s_n.png" % file)
	m.normal_scale = 0.8
	m.uv1_scale = Vector3.ONE * tiles


func _weave(m: StandardMaterial3D) -> void:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	m.detail_enabled = false


## How worn down the Colossus is, 0 to 1: its seams burn brighter.
func wear(part: float) -> void:
	for m: Material in _mats.values():
		if m is ShaderMaterial:
			m.set_shader_parameter("wound", part)


## Turns the figure into a bare outline of light, for a body that stands
## between the player's eye and the player.
func ghost(on: bool) -> void:
	if on == _ghost:
		return
	_ghost = on
	for m in meshes:
		m.material_override = _outline(team, key == "colossus") if on else null
	shade(not on)


static func _outline(side: int, giant: bool) -> ShaderMaterial:
	var id := "outline:%d%s" % [side, giant]
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://view/shaders/outline.gdshader")
		m.set_shader_parameter("hue", GLOW[side] if side < 2 else PACT)
		# A giant's outline fills the screen, so there is much less of it.
		m.set_shader_parameter("power", 0.3 if giant else 1.0)
		_mats[id] = m
	return _mats[id]


## A brief white flash over the whole figure.
func overlay(mat: Material) -> void:
	for m in meshes:
		m.material_overlay = mat


# --- Animation --------------------------------------------------------------

func _graph(player: AnimationPlayer) -> void:
	var g := AnimationNodeBlendTree.new()
	for side: String in ["", "2"]:
		var space := AnimationNodeBlendSpace1D.new()
		space.min_space = 0.0
		space.max_space = SPRINT_SPEED / RUN_SPEED
		space.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_INDEPENDENT if "SYNC_MODE_INDEPENDENT" in AnimationNodeBlendSpace1D else 0
		var gait: Array = GAIT[key]
		for i in gait.size():
			var a := AnimationNodeAnimation.new()
			a.animation = gait[i]
			space.add_blend_point(a, [0.0, 0.45, 1.0, SPRINT_SPEED / RUN_SPEED][i], -1, ["idle", "walk", "run", "sprint"][i])
		g.add_node("gait" + side, space)
		var ts := AnimationNodeTimeScale.new()
		g.add_node("pace" + side, ts)
		g.connect_node("pace" + side, 0, "gait" + side)
	var last := "pace"
	for i in 2:
		var a := AnimationNodeAnimation.new()
		a.animation = "Sword_Idle"
		g.add_node("act%d" % i, a)
		var ts := AnimationNodeTimeScale.new()
		g.add_node("rate%d" % i, ts)
		g.connect_node("rate%d" % i, 0, "act%d" % i)
		var shot := AnimationNodeOneShot.new()
		shot.fadein_time = 0.07
		shot.fadeout_time = 0.22
		shot.sync = true
		g.add_node("shot%d" % i, shot)
		g.connect_node("shot%d" % i, 0, last)
		g.connect_node("shot%d" % i, 1, "rate%d" % i)
		last = "shot%d" % i
	var legs := AnimationNodeBlend2.new()
	legs.sync = true
	legs.filter_enabled = true
	for b in LEGS:
		legs.set_filter_path(NodePath("Skeleton3D:" + b), true)
	g.add_node("legs", legs)
	g.connect_node("legs", 0, last)
	g.connect_node("legs", 1, "pace2")
	g.connect_node("output", 0, "legs")
	_tree = AnimationTree.new()
	_tree.tree_root = g
	player.get_parent().add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true


## Called every frame. `v` is the velocity in the figure's own space:
## x to its right, y forward, in m/s.
func stride(v: Vector2, delta: float) -> void:
	if _dead:
		return
	var s := v.length() / float(SCALE[key])
	var turn := 0.0
	var back := false
	if s > 0.3:
		turn = atan2(-v.x, v.y)
		if absf(turn) > deg_to_rad(110.0):
			back = true
			turn = wrapf(turn + PI, -PI, PI)
	posture.legs = turn
	posture.lean = Vector2(v.x * 0.012, v.y * 0.02)
	var top := SPRINT_SPEED / RUN_SPEED if (GAIT[key] as Array).size() > 3 and not back else 1.0
	var mix := clampf(s / RUN_SPEED, 0.0, top) if key != "colossus" else clampf(s / 0.6, 0.0, 1.0)
	mix = move_toward(_tree["parameters/gait/blend_position"], mix, delta * 6.0)
	var pace := 1.0
	if key == "colossus":
		pace = lerpf(1.0, clampf(s / 0.75, 0.7, 2.2), mix)
	elif s > 0.3:
		pace = clampf(s / (lerpf(WALK_SPEED, RUN_SPEED, clampf(mix, 0.2, 1.0)) if mix <= 1.0 else mix * RUN_SPEED), 0.6, 1.5)
	if back:
		pace = -pace
	_whole -= delta
	_legs_only = move_toward(_legs_only, 1.0 if s > 0.4 and _whole <= 0.0 else 0.0, delta * (7.0 if _whole <= 0.0 else 16.0))
	for side: String in ["", "2"]:
		_tree["parameters/gait%s/blend_position" % side] = mix
		_tree["parameters/pace%s/scale" % side] = pace
	_tree["parameters/legs/blend_amount"] = _legs_only


## Swaps the resting pose, for standing about rather than fighting.
func rest(clip: String) -> void:
	if clip == "Idle_Loop" and has_clip("Rest"):
		clip = "Rest"
	for side: String in ["", "2"]:
		var space: AnimationNodeBlendSpace1D = (_tree.tree_root as AnimationNodeBlendTree).get_node("gait" + side)
		(space.get_blend_point_node(0) as AnimationNodeAnimation).animation = clip


## Strikes the resting pose at once, so a new figure is never seen with its arms out.
func settle() -> void:
	stride(Vector2.ZERO, 0.1)
	_tree.advance(0.1)


## Plays a clip so that the moment `at` in it lands `lead` seconds from now.
func act(clip: String, at: float, lead: float, hold := false, rest := 1.0, whole := false) -> void:
	if _dead or not _clips.has_animation(clip):
		return
	_whole = (_clips.get_animation(clip).length - 0.35) if whole else 0.0
	_slot = 1 - _slot
	var g := _tree.tree_root as AnimationNodeBlendTree
	(g.get_node("act%d" % _slot) as AnimationNodeAnimation).animation = clip
	(g.get_node("shot%d" % _slot) as AnimationNodeOneShot).fadeout_time = 0.0 if hold else 0.25 * rest
	# The body is drawn a frame or two after the rules move on, so a strike sets
	# off that much early and is on its mark when the blow lands.
	var late := minf(get_process_delta_time(), 0.034) * 1.5
	_tree["parameters/rate%d/scale" % _slot] = clampf(at / maxf(lead - late, lead * 0.6), 0.3, 6.0)
	_tree["parameters/shot%d/request" % _slot] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
	if _slot == 0:
		# The new move lies under the old one, so the old one has to get out of the way at once.
		(g.get_node("shot1") as AnimationNodeOneShot).fadeout_time = 0.07
		_tree["parameters/shot1/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT


## After the strike lands the clip plays out at its own speed.
func follow_through(rate := 1.0) -> void:
	_tree["parameters/rate%d/scale" % _slot] = rate


## A blow that lands holds both bodies for a few frames, so it has weight.
func bite(seconds: float) -> void:
	if _dead or _tree.process_mode == PROCESS_MODE_DISABLED:
		return
	await get_tree().process_frame
	_tree.process_mode = PROCESS_MODE_DISABLED
	await get_tree().create_timer(seconds, false).timeout
	_tree.process_mode = PROCESS_MODE_INHERIT


func has_clip(clip: String) -> bool:
	return _clips.has_animation(clip)


func stop_act() -> void:
	_whole = 0.0
	for i in 2:
		_tree["parameters/shot%d/request" % i] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT


## Statues: settle into the first pose, then stop costing anything.
func freeze_soon() -> void:
	await get_tree().create_timer(0.15).timeout
	_tree.active = false
	posture.active = false
	var held := skeleton.find_bone("shield_0")
	if held >= 0:
		skeleton.set_bone_pose_rotation(held, posture.shield_pose)
	set_process(false)


func die() -> void:
	_legs_only = 0.0
	_tree["parameters/legs/blend_amount"] = 0.0
	posture.legs = 0.0
	posture.bow = 0.0
	act("Death01", 1.0, 0.8, true)
	_dead = true


func rise() -> void:
	_dead = false
	stop_act()


# --- Cloth ------------------------------------------------------------------

func _hang_cloth(full: bool) -> void:
	var roots: Array[int] = []
	for b in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(b)
		if n.ends_with("_0") and CLOTH.has(n.trim_suffix("_0").rstrip("0123456789")):
			roots.append(b)
	if roots.is_empty():
		return
	_cloth = SpringBoneSimulator3D.new()
	_cloth.setting_count = roots.size()
	for i in roots.size():
		var n := skeleton.get_bone_name(roots[i])
		var c: Array = CLOTH[n.trim_suffix("_0").rstrip("0123456789")]
		var end := roots[i]
		while not skeleton.get_bone_children(end).is_empty():
			end = skeleton.get_bone_children(end)[0]
		_cloth.set_root_bone(i, roots[i])
		_cloth.set_end_bone(i, end)
		_cloth.set_extend_end_bone(i, true)
		_cloth.set_end_bone_direction(i, SpringBoneSimulator3D.BONE_DIRECTION_FROM_PARENT)
		_cloth.set_end_bone_length(i, skeleton.get_bone_rest(end).origin.length())
		_cloth.set_stiffness(i, c[0])
		_cloth.set_drag(i, c[1])
		_cloth.set_gravity(i, c[2])
		_cloth.set_radius(i, c[3])
	skeleton.add_child(_cloth)
	if not full:
		return
	for pair: Array in [["pelvis", "spine_02", 0.175], ["spine_02", "neck_01", 0.19], ["thigh_l", "calf_l", 0.125], ["thigh_r", "calf_r", 0.125], ["calf_l", "foot_l", 0.11], ["calf_r", "foot_r", 0.11]]:
		var a := skeleton.find_bone(pair[0])
		var b := skeleton.find_bone(pair[1])
		var cap := SpringBoneCollisionCapsule3D.new()
		var rest := skeleton.get_bone_global_rest(a)
		var to := rest.affine_inverse() * skeleton.get_bone_global_rest(b).origin
		cap.bone = a
		cap.radius = pair[2]
		cap.height = to.length() + cap.radius * 2.0
		cap.position_offset = to * 0.5
		cap.rotation_offset = Quaternion(Vector3.UP, to.normalized())
		_cloth.add_child(cap)


func _process(_delta: float) -> void:
	# A blink or a respawn must not drag the cloak across the map.
	if _cloth and global_position.distance_squared_to(_last_at) > 6.0:
		_cloth.reset()
	_last_at = global_position


func bone_at(bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
