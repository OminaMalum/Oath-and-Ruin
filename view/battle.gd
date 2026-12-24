class_name Battle
extends Node3D
## A match being played: steps the World, turns input into Commands, and turns
## the World's events into pictures and sound.

signal finished(won: bool)

const START_PITCH := -0.227
const ARM := 5.2
const PIVOT := Vector3(0.80, 1.92, 0)
const BESIDE := 1.65  ## How far the eye swings out when a foe stands within reach.
const HUE := {
	"oathwarden": Color(1.0, 0.76, 0.36), "ruinscribe": Color(0.72, 0.46, 1.0), "thornwright": Color(0.62, 0.92, 0.36), "lanternkeeper": Color(1.0, 0.86, 0.52), "ashrunner": Color(0.74, 0.86, 1.0), "chainbound": Color(1.0, 0.42, 0.72),
	"soldier": Color(0.95, 0.9, 0.8), "acolyte": Color(0.9, 0.8, 0.6), "colossus": Color(0.75, 0.6, 1.0), "tower": Color(1, 0.8, 0.5),
}
## Abilities that show their reach while the key is held and fire on release.
const AIMED: Array[Ability.Shape] = [Ability.Shape.ZONE, Ability.Shape.BOLT, Ability.Shape.ARC]

var world: World
var me: Unit
var autoplay := false
var fx: Fx
var sounds: Sounds
var hud: Hud
var _tower := 0.0  ## 1 beside the Colossus: the eye steps back to fit it in.
var _close := 0.0  ## 1 with a foe right in front of you.
var camera: Camera3D
var views := {}
## Slot whose reach is being shown, or -1.
var aiming := -1
var locked := true
## The shots before the match. The world waits until they end.
var opening: Opening
## Set when a person watches bots play instead of playing.
var watcher: Watcher

var _order := Unit.Command.new()
var _taps := 0
var _vow := 0
var _recall := false
var _plea := 0
var pinged := {}  ## The last call by our side: its spot, kind and age.
var _yaw := 0.0
var _pitch := START_PITCH
var _arm := ARM
var _side := PIVOT.x
var _out := PIVOT.x  ## The place beside the champion the eye is heading for.
var _snap := false
var _heat := 0.0  ## Rises with blows between champions near the player.
var _fighting := false
var _shake := 0.0
var _punch := 0.0
var _kick := Vector2.ZERO
var _kick_v := Vector2.ZERO
var _time_tween: Tween
var _bolts := {}
var _zones := {}
var _ghosts: Array[UnitView] = []
var _reticle: MeshInstance3D
var _over := -1.0
var _was_hurt := 0.0
var _on_body := false
var _trigger := false


static func practice(key: String, random_seed: int) -> Battle:
	var b := create([], random_seed, 0)
	b.world.start_practice(key, random_seed)
	b.me = b.world.champions[0]
	return b


static func create(lineups: Array, random_seed: int, skill: int, auto := false) -> Battle:
	var b := Battle.new()
	b.autoplay = auto
	b.world = World.new()
	b.world.skill = [0.55, 0.8, 1.0][skill]
	b.fx = Fx.new()
	b.sounds = Sounds.new()
	if not lineups.is_empty():
		b.world.start(lineups, random_seed, -1 if auto else 0)
		b.me = b.world.champions[0]
	return b


func _ready() -> void:
	add_child(fx)
	add_child(sounds)
	for u in world.units:
		_on_event("spawn", {"unit": u})
		if not u.alive:
			views[u.id].fall()
	world.event.connect(_on_event)
	views[me.id].mine = true
	camera = Camera3D.new()
	camera.fov = Settings.fov
	camera.near = 0.08
	camera.far = 420.0
	add_child(camera)
	camera.make_current()
	_yaw = me.yaw
	hud = Hud.new()
	hud.battle = self
	add_child(hud)
	sounds.loop("amb_wind", -20.0)
	sounds.loop("falls", -60.0)
	_leaves()
	fx.warm()
	Sounds.warm(world.champions.map(func(u: Unit) -> String: return u.key))
	var fallen := EmberView.new()
	fallen.battle = self
	add_child(fallen)
	if watcher:
		watcher.battle = self
		add_child(watcher)
	_frame_camera(1.0, 0.0)
	if opening:
		opening.battle = self
		opening.done.connect(func() -> void:
			opening = null
			sounds.ear("horn_start", -8.0))
		add_child(opening)
	else:
		sounds.ear("horn_start", -8.0)


## Leaves on the wind around the camera.
func _leaves() -> void:
	var p := Fx.particles("dust", 46, 7.0, 0.11, Color(0.85, 0.42, 0.12, 0.95), 1.0)
	var m := p.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(16, 3, 16)
	m.direction = Vector3(1, -0.2, 0.4)
	m.spread = 20
	m.initial_velocity_min = 0.6
	m.initial_velocity_max = 1.8
	m.gravity = Vector3(0, -0.35, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.4
	# A pointed leaf folded along its spine, and none of them right in the lens.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge: Array[Vector3] = [Vector3(-0.06, 0, 0), Vector3(-0.025, 0.026, 0.012), Vector3(0.02, 0.020, 0.012), Vector3(0.06, 0, 0), Vector3(0.02, -0.020, 0.012), Vector3(-0.025, -0.026, 0.012)]
	for i in 6:
		for v: Vector3 in [Vector3.ZERO, edge[i], edge[(i + 1) % 6]]:
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.BACK)
			st.add_vertex(v)
	var mat := StandardMaterial3D.new()
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.2
	mat.distance_fade_max_distance = 3.0
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	p.draw_pass_1 = st.commit()
	m.angle_min = 0
	m.angle_max = 360
	m.particle_flag_rotate_y = true
	p.preprocess = 6.0
	p.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 20, 60))
	p.name = "Leaves"
	add_child(p)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("hero", Vector4.ZERO)
	world.close()
	Engine.time_scale = 1.0


# --- Input ------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if autoplay or opening or _over >= 0.0:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.0022 * Settings.sensitivity
		_yaw = wrapf(_yaw - e.relative.x * k, -PI, PI)
		_pitch = clampf(_pitch - e.relative.y * k, deg_to_rad(-55.0), deg_to_rad(18.0))
		return
	if e.is_echo():
		return
	if e is InputEventJoypadMotion:
		return  # sticks and triggers are read in _pad
	for slot in range(1, 5):
		if e.is_action("slot%d" % slot):
			_key(slot, e.is_pressed())
			return
	if not e.is_pressed():
		return
	if e.is_action("recall"):
		_recall = true
	elif e.is_action("gather") and me.alive:
		_plea = 1
	elif e.is_action("fall_back") and me.alive:
		_plea = 2
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		aiming = -1
	elif e is InputEventKey and e.physical_keycode in [KEY_1, KEY_2, KEY_3]:
		_vow = e.physical_keycode - KEY_0
	elif e is InputEventJoypadButton:
		if e.button_index == JOY_BUTTON_B:
			aiming = -1
		elif e.button_index in Keys.PAD_VOWS and not me.offers.is_empty():
			_vow = Keys.PAD_VOWS[e.button_index]


## A controller's look stick and triggers, once a frame.
func _pad(delta: float) -> void:
	if autoplay or opening or _over >= 0.0 or not Keys.pad:
		return
	var look := Keys.pad_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	# Slows a little over an enemy, so small corrections land.
	var pull := (0.55 if _on_body else 1.0) * Settings.sensitivity * look.length() * delta
	_yaw = wrapf(_yaw - look.x * 3.4 * pull, -PI, PI)
	_pitch = clampf(_pitch - look.y * 2.1 * pull, deg_to_rad(-55.0), deg_to_rad(18.0))
	var held := Keys.pad_axis(JOY_AXIS_TRIGGER_LEFT) > 0.5
	if held != _trigger:
		_trigger = held
		_key(4, held)


func _key(slot: int, down: bool) -> void:
	var a := me.kit[slot]
	if down:
		if not me.alive or not me.unlocked(slot) or me.cooldowns[slot] > 0.3:
			sounds.ear("ui_back", -6.0, 0.8)
			hud.refuse(slot)
			return
		if a.shape in AIMED:
			aiming = slot
		else:
			_taps |= 1 << slot
	elif aiming == slot:
		aiming = -1
		_taps |= 1 << slot


func _read_order() -> Unit.Command:
	var c := _order
	var side := Input.get_axis("left", "right")
	var ahead := Input.get_axis("back", "ahead")
	var fwd := Vector2(-sin(_yaw), -cos(_yaw))
	if Keys.pad:
		var walk := Keys.pad_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		side += walk.x
		ahead -= walk.y
	c.move = (fwd * ahead + Vector2(-fwd.y, fwd.x) * side).limit_length(1.0)
	c.aim = aim_point()
	c.press = _taps
	var swing := Input.is_action_pressed("slot0") or (Keys.pad and Keys.pad_axis(JOY_AXIS_TRIGGER_RIGHT) > 0.4)
	if swing and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and aiming < 0:
		c.press |= 1
	c.vow = _vow
	c.recall = _recall
	c.plea = _plea
	_taps = 0
	_vow = 0
	_recall = false
	_plea = 0
	return c


## The point under the crosshair: a body if the ray touches one, else the floor.
func aim_point() -> Vector2:
	var from := camera.global_position
	var dir := -camera.global_basis.z
	var best := 1e9
	var found := Vector2.INF
	var help := 0.75 if Keys.pad else 0.25  # a stick is coarser than a mouse
	for u in world.units:
		if not u.alive or u.team == me.team:
			continue
		var v: UnitView = views[u.id]
		var mid := v.position + Vector3(0, v.height * 0.5, 0)
		var along := (mid - from).dot(dir)
		if along < 2.0 or along > best or along > 45.0:
			continue
		var near := from + dir * along
		if Vector2(near.x - mid.x, near.z - mid.z).length() < u.radius + help and absf(near.y - mid.y) < v.height * 0.55:
			best = along
			found = u.pos
	_on_body = found != Vector2.INF
	if _on_body:
		return found
	var far := 45.0
	if dir.y < -0.03:
		far = minf(far, from.y / -dir.y)
	var hit := from + dir * far
	return Vector2(hit.x, hit.z)


# --- The clock --------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if world.winner >= 0 or opening:
		return
	if autoplay:
		world.step()
	else:
		world.step({me.id: _read_order()})


func _process(delta: float) -> void:
	_pad(delta)
	_heat = maxf(0.0, _heat - delta * 0.18)
	var alpha := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	if not autoplay and not opening and me.alive and me.can_act() and not (me.acting and me.act_released):
		# The player's own body answers the mouse now, not at the next tick.
		me.face(aim_point() - me.pos)
	for v: UnitView in views.values():
		v.tick(alpha, delta)
	for i in range(_ghosts.size() - 1, -1, -1):
		_ghosts[i].tick(alpha, delta)
	_fly(alpha, delta)
	_frame_camera(delta, alpha)
	_show_reach()
	($Leaves as Node3D).position = get_viewport().get_camera_3d().global_position + Vector3(0, 0.5, 0)
	if _over >= 0.0:
		_over += delta
		if _over > 5.5:
			_over = -1e9
			finished.emit(world.winner == me.team)


func _warm(d: Dictionary) -> void:
	var u: Unit = d.unit
	var by: Unit = d.by
	if u.kind == Unit.Kind.CORE and world.core_open(u.team):
		_heat = 1.6
	elif by and u.is_champion() and by.is_champion():
		var near := 1.0 if u == me or by == me else (0.6 if u.pos.distance_to(me.pos) < 15.0 else 0.0)
		_heat = minf(_heat + near * d.amount / (u.max_hp * 0.4), 1.6)


## What the music should be playing.
func mood() -> String:
	if world.winner >= 0:
		return "victory" if world.winner == me.team or watcher else "defeat"
	if opening:
		return "calm"
	if _heat >= 1.0:
		_fighting = true
	elif _heat <= 0.3:
		_fighting = false
	return "fight" if _fighting else "calm"


## Moves the camera and the screen to another champion.
func follow(u: Unit) -> void:
	if u == me:
		return
	views[me.id].mine = false
	views[me.id].figure.visible = true
	me = u
	views[me.id].mine = true
	hud.followed()
	_settle()


## The Colossus that matters now: the one that marches, else the wild one.
func boss() -> Unit:
	return world.marching if world.marching else world.colossus


## The Colossus is close enough to matter: its own bar goes up.
func boss_near() -> bool:
	var c := boss()
	return c != null and c.alive and not opening and _over < 0.0 and c.pos.distance_to(me.pos) < 24.0


## Sets the camera straight behind the player after a jump across the map.
func _settle() -> void:
	_yaw = me.yaw
	_pitch = START_PITCH
	_snap = true


func _frame_camera(delta: float, _alpha: float) -> void:
	if _over >= 0.0:
		_frame_end(delta)
		return
	var v: UnitView = views[me.id]
	if autoplay:
		_yaw = lerp_angle(_yaw, me.yaw, 1.0 - exp(-5.0 * delta))
	var focus := v.position
	var arm := ARM
	if not me.alive:
		arm = 7.5
	else:
		arm += 2.6 * _tower
	var turn := Basis(Vector3.UP, _yaw)
	var tilt := turn * Basis(Vector3.RIGHT, _pitch)
	# The eye looks over the right shoulder, less so with a wall at that side.
	# With a foe within reach it swings wider, so your own back never hides them.
	var out := lerpf(PIVOT.x, BESIDE, _close)
	_out = _best_shoulder(focus, turn, tilt.z, out, arm)
	out = _out
	_side = out if _snap else lerpf(_side, out, 1.0 - exp(-4.0 * delta))
	# The eye rises with the length of the arm, so your feet stay above the bar
	# of abilities whether a wall has pushed the eye close or a giant sent it back.
	var pivot := focus + Vector3(0, PIVOT.y * clampf(_arm / ARM, 0.72, 1.45), 0) + turn * Vector3(_side, 0, 0)
	# The arm shortens for a wall, but never so far that you lose sight of
	# yourself. A wall still in the way then goes (step_aside.gdshaderinc).
	if _over < 0.0 and not opening:
		arm = _clear_arm(pivot, tilt.z, arm)
	_arm = arm if _snap else lerpf(_arm, arm, 1.0 - exp((-14.0 if arm < _arm else -2.5) * delta))
	_snap = false
	var pos := pivot + tilt.z * _arm
	pos.y = maxf(pos.y, 0.35 + Stage.rise(pos.x, pos.z))
	var deep := clampf(0.1 - Field.clearance(Vector2(pos.x, pos.z)), 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("hero", Vector4(focus.x, focus.y + 1.2, focus.z, 1.0 + deep if _over < 0.0 and not opening else 0.0))
	_see_through(pos, focus)
	_shake = maxf(0.0, _shake - delta * 2.6)
	_punch = lerpf(_punch, 0.0, 1.0 - exp(-12.0 * delta))
	_kick_v += (-_kick * 190.0 - _kick_v * 19.0) * minf(delta, 0.03)
	_kick += _kick_v * minf(delta, 0.03)
	var t := Time.get_ticks_msec() * 0.001
	var k := _shake * _shake
	camera.position = pos
	sounds.level("falls", -14.0 - pos.distance_to(Vector3(-37.0, 3.0, 0.0)) * 0.75)
	camera.basis = tilt * Basis.from_euler(Vector3(sin(t * 47.0) * 0.022 * k + _punch * 0.012 * Settings.shake + _kick.y * 0.35, sin(t * 53.0 + 1.0) * 0.022 * k - _kick.x * 0.30, sin(t * 41.0 + 2.0) * 0.016 * k - _kick.x * 0.25))
	var want := Settings.fov + (6.0 if me.dash_left > 0.0 else 9.0 * me.run) - (4.0 if aiming >= 0 else 0.0)
	camera.fov = lerpf(camera.fov, want, 1.0 - exp(-10.0 * delta))


## The place beside the champion from which the eye can stand furthest back with
## the least stone at its elbow. The right shoulder wins a tie, and so does the
## place it already has.
func _best_shoulder(focus: Vector3, turn: Basis, back: Vector3, want: float, arm: float) -> float:
	if _over >= 0.0 or opening or not me.alive:
		return want
	var here := Vector2(focus.x, focus.z)
	var right := Vector2(turn.x.x, turn.x.z)
	var way := Vector2(back.x, back.z)
	var best := want
	var top := -INF
	# Never so wide that the champion slides off the edge of the screen.
	for side: float in [want, want + 0.6, want + 1.3, 0.3, -want, -want - 0.6, -want - 1.3]:
		var out := clampf(side, -1.9, 1.9)
		var open := INF
		for k: float in [0.35, 0.7, 1.0]:
			open = minf(open, Field.clearance(here + right * out * k))
		if open < 0.25:
			continue
		var far := 0.4
		var room := open
		while far < arm:
			var c := Field.clearance(here + right * out + way * far)
			if c < 0.22:
				break
			room = minf(room, c)
			far += 0.3
		# What stands just ahead at that side fills half the view too.
		room = minf(room, Field.clearance(here + right * out - way * 1.6))
		var score := minf(far, arm) * 1.4 + minf(room, 1.7) * 1.7 - absf(out - want) * 0.40 - (0.35 if out < 0.0 else 0.0) + (0.45 if absf(out - _out) < 0.35 else 0.0)
		if score > top:
			top = score
			best = out
	return best


## The last shot: low before the broken Oathstone, drifting past it. It is set
## in the open court, so no wall can stand in front of it.
func _frame_end(delta: float) -> void:
	var core := world.cores[1 - world.winner]
	var out := -signf(core.pos.y)
	RenderingServer.global_shader_parameter_set("hero", Vector4.ZERO)
	_shake = maxf(0.0, _shake - delta * 2.0)
	var k := _shake * _shake
	var t := Time.get_ticks_msec() * 0.001
	var far := 1.0 - exp(-_over * 0.5)
	camera.position = Vector3(core.pos.x + lerpf(5.6, 2.2, far), lerpf(1.3, 2.3, far), core.pos.y + out * lerpf(9.0, 11.5, far))
	camera.fov = 60.0
	camera.look_at(Vector3(core.pos.x, lerpf(4.0, 2.9, far), core.pos.y))
	camera.basis *= Basis.from_euler(Vector3(sin(t * 47.0) * 0.02, sin(t * 53.0) * 0.02, 0) * k)
	_see_through(camera.position, Vector3(me.pos.x, 0, me.pos.y))


## The longest arm, up to `want`, that does not reach through a wall.
## A body between the eye and the champion becomes an outline, and so does the
## champion's own when a wall has pushed the eye against it.
func _see_through(eye: Vector3, focus: Vector3) -> void:
	var live := _over < 0.0 and not opening
	var near := 0.0
	var to := focus + Vector3(0, 1.0, 0) - eye
	var ahead := Vector2(-sin(_yaw), -cos(_yaw))
	for u in world.units:
		var v: UnitView = views[u.id]
		if u.kind == Unit.Kind.TOWER:
			var axis := Vector2(v.position.x, v.position.z)
			var lens := Vector2(eye.x, eye.z)
			var on_line := Geometry2D.get_closest_point_to_segment(axis, lens, Vector2(focus.x, focus.z))
			v.step_aside(live and (axis.distance_to(lens) < (3.6 if u.alive else 2.6) or (on_line.distance_to(axis) < 1.5 and on_line.distance_to(Vector2(focus.x, focus.z)) > 0.9)))
		if v.figure == null:
			continue
		var gap := v.position - focus
		if u.alive and u.team != me.team:
			var flat := Vector2(gap.x, gap.z)
			if flat.length() < 5.0 and flat.normalized().dot(ahead) > 0.55:
				near = 1.0
		if u == me:
			v.figure.ghost(live and me.alive and _arm < 1.1)
			continue
		var body := v.position + Vector3(0, minf(v.height, 2.2) * 0.5, 0) - eye
		var share := clampf(body.dot(to) / to.length_squared(), 0.0, 1.0)
		var off := (body - to * share)
		var wide := v.u.radius + (0.55 if share < 0.55 else 0.3)
		if u.kind == Unit.Kind.COLOSSUS:
			# Anything this big between the two, or right by the lens, is in the way.
			var line := Geometry3D.get_closest_point_to_segment(v.position + Vector3(0, 2.0, 0), eye, focus + Vector3(0, 1.6, 0))
			var gone := line.distance_to(focus) > 2.4 and Vector2(line.x - v.position.x, line.z - v.position.z).length() < 2.7
			v.figure.ghost(live and gone)
			continue
		v.figure.ghost(live and body.length() < to.length() - 0.5 and share < 0.86 and Vector2(off.x, off.z).length() < wide and absf(off.y) < v.height * 0.5 + 0.35)
	var giant := boss()
	var big := giant != null and giant.alive and boss_near() and giant.pos.distance_to(me.pos) < 12.0
	_tower = move_toward(_tower, 1.0 if big else 0.0, get_process_delta_time() * 1.4)
	_close = move_toward(_close, near, get_process_delta_time() * 2.5)


func _clear_arm(pivot: Vector3, back: Vector3, want: float) -> float:
	var far := 0.4
	while far < want:
		var p := pivot + back * far
		if p.y > 5.5:
			return want
		if Field.clearance(Vector2(p.x, p.z)) < 0.22:
			return maxf(far - 0.2, 2.6)
		far += 0.15
	return want


## Which way the view is thrown by your own moves: right, up. Alternating blows alternate.
const KICK := {"twin_knives": Vector2(0.5, 0.1), "pactlash": Vector2(0.8, 0.0), "arcane_bolt": Vector2(0.15, 0.35), "wick_spark": Vector2(0.1, -0.3),
	"longbow": Vector2(0.0, 0.4), "heartseeker": Vector2(0.0, 1.8), "unmaking_lance": Vector2(0.0, 1.5), "searing_light": Vector2(0.0, -0.9),
	"debt_collector": Vector2(0.3, -0.9), "ember_knife": Vector2(0.5, -0.4), "covenant_severed": Vector2(0.0, -1.8)}


## Throws the view a little and lets it spring back.
func kick(way: Vector2) -> void:
	_kick_v += way * Settings.shake


## Time itself flinches. `hold` is in real seconds.
func slow_time(depth: float, hold: float, back: float) -> void:
	if _over >= 0.0 or opening or autoplay:
		return
	if _time_tween:
		_time_tween.kill()
	Engine.time_scale = depth
	_time_tween = create_tween().set_ignore_time_scale()
	_time_tween.tween_interval(hold)
	_time_tween.tween_property(Engine, "time_scale", 1.0, back)


func shake(amount: float, at := Vector3.INF) -> void:
	if at != Vector3.INF:
		amount *= clampf(1.4 - at.distance_to(camera.position) / 22.0, 0.0, 1.0)
	_shake = clampf(_shake + amount * Settings.shake, 0.0, 1.0)
	if Keys.pad and amount > 0.05 and not autoplay:
		for id in Input.get_connected_joypads():
			Input.start_joy_vibration(id, minf(amount, 0.7), minf(amount * 0.8, 0.6), 0.16)


func _show_reach() -> void:
	if _reticle:
		_reticle.queue_free()
		_reticle = null
	if aiming < 0 or not me.alive:
		aiming = -1
		return
	var a := me.kit[aiming]
	var aim := aim_point()
	var from: Vector3 = views[me.id].position
	var c := Color(0.95, 0.9, 0.75, 0.9)
	match a.shape:
		Ability.Shape.ZONE:
			_reticle = Fx.mark(a.radius, c, 3)
			var p := me.pos + (aim - me.pos).limit_length(a.reach)
			_reticle.position = Vector3(p.x, 0.09, p.y)
		Ability.Shape.ARC:
			_reticle = Fx.mark(a.reach, c, 3)
			_reticle.position = from + Vector3(0, 0.09, 0)
		_:
			_reticle = MeshInstance3D.new()
			var q := PlaneMesh.new()
			q.size = Vector2(a.width * 2.0, a.reach)
			q.center_offset = Vector3(0, 0, -a.reach * 0.5)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(c, 0.22)
			q.material = m
			_reticle.mesh = q
			_reticle.position = from + Vector3(0, 0.09, 0)
			var d := aim - me.pos
			_reticle.rotation.y = atan2(-d.x, -d.y)
			for i in a.fan - 1:
				# The outer shots of a fan, left and right in turn.
				var more := MeshInstance3D.new()
				more.mesh = q
				more.rotation.y = deg_to_rad(a.fan_gap) * (i / 2 + 1) * (1.0 if i % 2 else -1.0)
				_reticle.add_child(more)
	add_child(_reticle)


# --- Shots in the air -------------------------------------------------------

func _make_bolt(b: World.Bolt, big: bool) -> void:
	var src: UnitView = views.get(b.owner)
	var hue: Color = HUE.get(src.u.key, Color.WHITE)
	if not src.u.is_champion():
		hue = Figure.GLOW[b.team]
	var n := Node3D.new()
	if b.ability.tag == "hook":
		var from := src.muzzle()
		add_child(n)
		n.position = from
		var c := Chain.make(src.muzzle, func() -> Vector3: return n.position if is_instance_valid(n) else src.muzzle(), hue, true)
		add_child(c)
		_bolts[b.id] = {"node": n, "bolt": b, "off": from - Vector3(b.pos.x, 0, b.pos.y), "hue": hue, "chain": c}
		return
	var arrow := src.u.key == "thornwright"
	var length := 2.2
	var width := 0.12
	match b.ability.id:
		"unmaking_lance":
			length = 6.0
			width = 0.34
		"heartseeker":
			length = 7.0
			width = 0.28
		"tower_shot":
			length = 3.4
			width = 0.42
		"longbow":
			length = 4.6
			width = 0.10
		"arcane_bolt":
			length = 1.6
			width = 0.13
		"wick_spark":
			length = 0.9
			width = 0.16
		"ember_knife":
			length = 2.4
			width = 0.22
		"searing_light":
			length = 2.6
			width = 0.5
	if big:
		width *= 1.8
	n.add_child(Fx.streak(length, width, hue))
	var body := MeshInstance3D.new()
	if arrow:
		body.mesh = Fx.arrow()
		if b.ability.id == "heartseeker" or big:
			body.scale = Vector3.ONE * 1.35
	elif b.ability.id == "arcane_bolt":
		# A shard of a broken word, turning as it flies.
		body.mesh = Fx.glyph()
		body.material_override = Fx.ink(hue, 1.5)
		body.scale = Vector3.ONE * (1.5 if big else 1.0)
		body.create_tween().set_loops().tween_property(body, "rotation:z", TAU, 0.5).from(0.0)
	elif b.ability.id == "unmaking_lance":
		# A sentence torn off the page: a long letter in front and the rest of
		# the line turning after it, never a plain ball of light.
		for i in 4:
			var letter := MeshInstance3D.new()
			letter.mesh = Fx.glyph()
			letter.material_override = Fx.ink(hue, 1.7 - i * 0.25)
			letter.scale = Vector3(1.0, 1.0, 1.9 if i == 0 else 1.0) * (2.1 - i * 0.38) * (1.3 if big else 1.0)
			letter.position.z = i * 0.85
			letter.rotation.z = i * 1.3
			n.add_child(letter)
			letter.create_tween().set_loops().tween_property(letter, "rotation:z", TAU * (1.0 if i % 2 else -1.0), 0.45 + i * 0.1).as_relative()
	elif b.ability.id == "wick_spark":
		# A lick of flame off the lantern.
		n.add_child(Fx.flame(0.75 if not big else 1.1))
	else:
		var s := SphereMesh.new()
		s.radius = width * 0.75
		s.height = width * 1.5
		s.radial_segments = 12
		s.rings = 6
		body.mesh = s
		body.rotation.x = PI / 2
		body.material_override = Stage.glow(hue.lightened(0.15), 1.6)
		if b.ability.id == "searing_light":
			# A small sun: a hot core with a corona, not a ball.
			body.scale = Vector3.ONE * 0.42
			var corona := Fx.particles("spark", 22, 0.22, 0.55, hue, 1.8)
			var m := corona.process_material as ParticleProcessMaterial
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
			m.emission_sphere_radius = 0.16
			m.radial_accel_min = 6.0
			m.radial_accel_max = 14.0
			m.gravity = Vector3.ZERO
			n.add_child(corona)
	n.add_child(body)
	if (src.u.is_champion() and b.ability.fan == 1) or b.ability.id == "tower_shot":
		var l := OmniLight3D.new()
		l.light_color = hue
		l.light_energy = 1.3
		l.omni_range = 4.0
		n.add_child(l)
	add_child(n)
	var from := src.muzzle()
	n.position = from
	_bolts[b.id] = {"node": n, "bolt": b, "off": from - Vector3(b.pos.x, 0, b.pos.y), "hue": hue}


func _fly(alpha: float, delta: float) -> void:
	for id: int in _bolts:
		var d: Dictionary = _bolts[id]
		var b: World.Bolt = d.bolt
		var p := b.last_pos.lerp(b.pos, alpha)
		var off: Vector3 = d.off
		var target := world.unit(b.target)
		if target and views.has(b.target):
			var left := maxf(target.pos.distance_to(p), 0.1)
			off.y = lerpf(off.y, 1.2, clampf(b.ability.speed * delta / left, 0.0, 1.0))
			off.x = lerpf(off.x, 0.0, delta * 6.0)
			off.z = lerpf(off.z, 0.0, delta * 6.0)
		else:
			off = off.lerp(Vector3(0, 1.15, 0), 1.0 - exp(-9.0 * delta))
		d.off = off
		var n: Node3D = d.node
		var at := Vector3(p.x, 0, p.y) + off
		var way := at - n.position
		if way.length_squared() > 0.0004 and absf(way.normalized().y) < 0.98:
			n.look_at_from_position(at, at + way)
		else:
			n.position = at


func _on_event(what: String, d: Dictionary) -> void:
	match what:
		"spawn":
			var u: Unit = d.unit
			var v := UnitView.make(u, fx, sounds)
			views[u.id] = v
			add_child(v)
			if u.kind == Unit.Kind.COLOSSUS:
				v.stepped.connect(func(at: Vector3) -> void: shake(0.32, at))
		"bolt":
			_make_bolt(d.bolt, d.big)
		"bolt_end":
			var b: World.Bolt = d.bolt
			if _bolts.has(b.id):
				if _bolts[b.id].has("chain"):
					_reel(_bolts[b.id].chain, _bolts[b.id].node.position)
				_bolts[b.id].node.queue_free()
				_bolts.erase(b.id)
		"wall_hit":
			var b: World.Bolt = d.bolt
			var at := Vector3(d.at.x, 1.15, d.at.y)
			var hue: Color = _bolts[b.id].hue if _bolts.has(b.id) else Color.WHITE
			fx.burst(at, hue, 8, 3.5, 0.08, 0.35, Vector3(-b.dir.x, 0.4, -b.dir.y), 50.0)
			fx.dust(at, 4, 0.5, 1.0)
		"begin":
			_on_begin(d.unit, d.ability)
		"release":
			_on_release(d.unit, d.ability, d.dir, d.big)
		"broken":
			views[d.unit.id].broken()
		"connect":
			if d.unit == me:
				shake(0.34 if d.big else 0.2)
				_punch = 1.0
		"hit":
			_warm(d)
			_on_hit(d)
		"death":
			_on_death(d.unit, d.by)
		"revive":
			views[d.unit.id].revive()
			sounds.at("respawn", views[d.unit.id].position, -8.0)
			if d.unit == me:
				_settle()
		"zone":
			var z: World.Zone = d.zone
			if z.ability.id == "thornstorm":
				# Every wave is in the air before it lands, and stays where it fell.
				for i in z.ability.strikes:
					fx.volley(Vector3(z.pos.x, 0.0, z.pos.y), z.ability.radius, 11, z.ability.delay + i * World.PULSE, 0.5 + (z.ability.strikes - i) * World.PULSE, i * 1.3)
			elif z.ability.id == "unmaking_word":
				fx.stamp(Vector3(z.pos.x, 0.0, z.pos.y), z.ability.radius * 0.94, HUE["ruinscribe"], z.ability.delay)
			var by := world.unit(z.owner)
			var mode: int = {"thornwright": 1, "colossus": 4, "chainbound": 5, "lanternkeeper": 6}.get(by.key if by else "", 0)
			# The rim is the team's, the sign inside is the champion's. Our own
			# are faint, because only theirs have to be stepped out of.
			var ours := z.team == me.team
			var m := Fx.mark(z.ability.radius, Color(0.45, 0.92, 0.86, 0.55) if ours else Color(1.0, 0.40, 0.18, 1.0), mode)
			Fx.mat(m).set_shader_parameter("sign_hue", HUE.get(by.key if by else "", Color.WHITE))
			m.position = Vector3(z.pos.x, 0.06, z.pos.y)
			add_child(m)
			m.create_tween().tween_property(Fx.mat(m), "shader_parameter/fill", 1.0, z.ability.delay).from(0.0)
			_zones[z.id] = m
			if z.ability.tag == "follow":
				_carry(m, z)
		"burst":
			_on_burst(d.zone)
		"zone_end":
			var z: World.Zone = d.zone
			if _zones.has(z.id):
				var m: MeshInstance3D = _zones[z.id]
				_zones.erase(z.id)
				var t := m.create_tween()
				t.tween_property(Fx.mat(m), "shader_parameter/fade", 0.0, 0.3)
				t.tween_callback(m.queue_free)
		"nova":
			_on_nova(d.unit, d.ability)
		"blink":
			var v: UnitView = views[d.unit.id]
			var a := Vector3(d.from.x, 1.0, d.from.y)
			var b := Vector3(d.to.x, 1.0, d.to.y)
			fx.burst(a, HUE.ruinscribe, 26, 4.0, 0.14, 0.6, Vector3.UP, 180.0, -1.0)
			fx.burst(b, HUE.ruinscribe, 26, 4.0, 0.14, 0.6, Vector3.UP, 180.0, -1.0)
			fx.beam(a, b, 0.5, HUE.ruinscribe, 0.35)
			fx.ring(b, 2.2, HUE.ruinscribe)
		"swing":
			_swing(d.unit, d.to)
		"drag":
			_haul(d.unit, d.by)
			views[d.unit.id].hauled()
			if d.by.key == "chainbound" and (d.by.acting == null or d.by.act_released):
				views[d.by.id].heave()
		"stun":
			sounds.at("stun", views[d.unit.id].position, -8.0)
			if d.unit == me:
				shake(0.5)
		"light":
			fx.mote(views[d.from.id].chest(), views[d.unit.id], HUE.lanternkeeper)
		"heal":
			var v: UnitView = views[d.unit.id]
			if d.amount > 100.0:
				fx.lift(v, HUE.lanternkeeper, 40, 1.2)
			else:
				fx.lift(v, HUE.lanternkeeper, 7, 0.6)
		"shield":
			sounds.at("shield", views[d.unit.id].position, -10.0)
		"clause":
			var v: UnitView = views[d.unit.id]
			fx.burst(v.chest(), HUE.ruinscribe, 30, 7.0, 0.16, 0.6)
			fx.ring(v.position, 2.4, HUE.ruinscribe)
			sounds.at("clause", v.position, -4.0)
		"seam":
			var v: UnitView = views[d.unit.id]
			fx.burst(v.chest(), Color(1.0, 0.55, 0.25), 16, 7.0, 0.1, 0.4)
			sounds.at("seam", v.position, -6.0)
		"slip":
			var v: UnitView = views[d.unit.id]
			var way := Vector3(d.way.x, 0, d.way.y)
			fx.dust(v.position + Vector3(0, 0.15, 0) - way * 0.3, 7, 0.9, 2.0)
			if d.unit.key == "thornwright":
				v.leap(d.far / d.pace + 0.08, 0.42)
				sounds.at("dash", v.position, -14.0, 1.5)
			elif d.far > 1.2:
				sounds.at("dash", v.position, -8.0, 1.6)
				var w := Wake.make(v, HUE[d.unit.key])
				add_child(w)
				w.create_tween().tween_property(w, "running", false, 0.0).set_delay(d.far / d.pace)
		"rally":
			for u in world.units:
				if u.alive and u.team == d.team and u.kind == Unit.Kind.MINION and views.has(u.id):
					fx.lift(views[u.id], Fx.GOLD, 5, 0.7)
			if d.team == me.team:
				sounds.ear("horn_ally", -15.0, 1.3)
		"echo":
			var p := Vector3(d.at.x, 0.8, d.at.y)
			fx.ring(p, 3.2, Fx.GOLD, 0.35)
			fx.burst(p, Fx.GOLD, 16, 6.0)
		"level":
			var v: UnitView = views[d.unit.id]
			fx.lift(v, Fx.GOLD)
			if d.unit == me:
				sounds.ear("level_up", -8.0)
		"offer":
			if d.unit == me:
				sounds.ear("flourish", -10.0)
		"vow":
			var v: UnitView = views[d.unit.id]
			fx.lift(v, Color(1.0, 0.5, 0.3), 40, 1.3)
			fx.ring(v.position, 2.6, Fx.GOLD, 0.6)
			if Kits.VOWS[d.vow].has("great"):
				fx.beam(v.position + Vector3(0.1, 14, 0), v.position, 0.7, HUE[d.unit.key], 0.9)
				fx.scar(v.position, 2.6, HUE[d.unit.key])
				shake(0.4, v.position)
				if d.vow == "giant":
					v.grow(1.16)
			if d.unit == me:
				sounds.ear("upgrade", -6.0)
		"plea":
			if d.unit.team == me.team:
				_mark_plea(d.plea)
		"recall", "recall_stop", "recall_done":
			var v: UnitView = views[d.unit.id]
			v.recall(what == "recall")
			if what == "recall_done":
				fx.lift(v, Figure.GLOW[d.unit.team], 40)
			if d.unit == me:
				if what == "recall":
					sounds.loop("recall", -10.0)
				else:
					sounds.stop("recall")
					if what == "recall_done":
						sounds.ear("recall_done", -8.0)
						_settle()
		"tower_lock":
			var v: UnitView = views[d.unit.id]
			var t: UnitView = views[d.target.id]
			fx.beam(v.muzzle(), t.chest(), 0.10, Figure.GLOW[d.unit.team], 0.6)
			if d.target == me:
				sounds.ear("ward_rise", -6.0, 1.4)
		"tower_down":
			sounds.at("tower_fall", views[d.unit.id].position, 4.0)
			shake(0.8, views[d.unit.id].position)
			sounds.ear("horn_ally" if d.unit.team != me.team else "horn_enemy", -9.0)
		"colossus":
			sounds.ear("objective", -8.0)
			fx.dust(views[d.unit.id].position, 40, 3.0, 5.0)
		"bound":
			sounds.ear("flourish_big" if d.team == me.team else "horn_enemy", -8.0)
			fx.ring(views[d.unit.id].position, 7.0, Figure.GLOW[d.team], 0.8)
			fx.lift(views[d.unit.id], Figure.GLOW[d.team], 60, 1.6)
		"surge":
			var v: UnitView = views[d.unit.id]
			fx.lift(v, Fx.GOLD, 34, 0.9)
			fx.ring(v.position, 2.2, Fx.GOLD, 0.4)
			if d.unit == me:
				sounds.ear("flourish", -9.0, 1.25)
		"ember_soon":
			sounds.ear("ward_rise", -9.0, 0.8)
		"ember":
			var at := Vector3(d.at.x, 0.05, d.at.y)
			fx.ring(at, 7.0, EmberView.HUE, 0.8)
			fx.burst(at, EmberView.HUE, 60, 12.0, 0.2, 0.9, Vector3.UP, 70.0, 9.0)
			fx.dust(at, 30, 2.6, 6.0)
			fx.flash(at + Vector3(0, 1.5, 0), EmberView.HUE, 8.0, 14.0, 0.5)
			sounds.at("area_land", at, 4.0, 0.7)
			shake(0.7, at)
			pinged = {"at": d.at, "born": world.time, "hue": EmberView.HUE}
		"ember_taken":
			var at := Vector3(d.at.x, 1.5, d.at.y)
			fx.burst(at, EmberView.HUE, 50, 9.0, 0.16, 0.8)
			fx.flash(at, EmberView.HUE, 6.0, 12.0, 0.4)
			for c in world.champions:
				if c.team == d.team and c.alive:
					fx.lift(views[c.id], EmberView.HUE, 40, 1.3)
			sounds.ear("upgrade" if d.team == me.team else "horn_enemy", -7.0 if d.team == me.team else -13.0)
		"font":
			fx.lift(views[d.unit.id], Color(0.4, 1.0, 0.8), 40)
			sounds.at("heal", views[d.unit.id].position, -4.0)
		"kill":
			if d.by == me:
				slow_time(0.22, 0.16, 0.35)
				kick(Vector2(0.0, -1.2))
			if d.unit.team != me.team:
				sounds.ear("kill_ally", -7.0, 1.12 if d.by == me else 1.0)
			else:
				sounds.ear("kill_enemy", -9.0)
		"victory":
			_over = 0.0
			_slow_finish()
			aiming = -1
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			sounds.ear("core_fall", -4.0)
	if hud:
		hud.on_event(what, d)


## The last blow lands in slow motion, then time runs on.
func _slow_finish() -> void:
	if _time_tween:
		_time_tween.kill()
	Engine.time_scale = 0.22
	var t := create_tween().set_ignore_time_scale()
	t.tween_interval(1.0)
	t.tween_property(Engine, "time_scale", 1.0, 0.7)


func _on_begin(u: Unit, a: Ability) -> void:
	var v: UnitView = views[u.id]
	v.begin(a)
	sounds.cue(Cues.BEGIN.get(a.id, []), v.position)
	var third := a.tag == "third_swing" and u.swing == 3
	var air := Cues.swing(a.id, third or (a.id == "pactlash" and u.keen_t > 0.0))
	if air:
		# The blade is heard coming, so the loudest of it is the moment it lands.
		get_tree().create_timer(maxf(a.windup - float(air[2]), 0.0), false).timeout.connect(func() -> void:
			if u.alive and u.acting == a:
				sounds.at(air[0], v.position, air[1], air[3] if air.size() > 3 else 1.0, 0.04))
	var hue: Color = HUE.get(u.key, Color.WHITE)
	if a.windup >= 0.35 and u.is_champion():
		# A long windup gathers light in the hand: the warning an enemy reads.
		var p := Fx.particles("spark", 16, 0.35, 0.12, hue, 3.0)
		var m := p.process_material as ParticleProcessMaterial
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
		m.emission_sphere_radius = 0.7
		m.radial_accel_min = -14.0
		m.radial_accel_max = -9.0
		m.gravity = Vector3.ZERO
		v.add_child(p)
		p.global_position = v.muzzle()
		get_tree().create_timer(a.windup, false).timeout.connect(p.queue_free)
	if u.is_champion() and a == u.kit[4]:
		fx.gather(v, hue, a.windup)
	if u.key == "ruinscribe" and not a.basic and a.windup >= 0.2:
		# The clause is written in the air before it is spoken.
		# Small, and held out in front of the staff hand, so it is a thing they
		# make and not a hoop they stand in. Letters fly in and are swallowed.
		var wide := {"unmaking_word": 0.85, "unmaking_lance": 0.62}.get(a.id, 0.45) as float
		var seal := Fx.mark(wide, Color(hue, 0.95), 0)
		Fx.mat(seal).set_shader_parameter("sign_hue", hue.lightened(0.45))
		add_child(seal)
		var letters: Array[MeshInstance3D] = []
		for i in 5:
			var l := MeshInstance3D.new()
			l.mesh = Fx.glyph()
			l.material_override = Fx.ink(hue.lightened(0.2), 2.4)
			l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(l)
			letters.append(l)
		var place := func(k: float) -> void:
			var way := Vector3(u.facing().x, 0, u.facing().y)
			var at := v.muzzle() + way * 0.55
			var up := Basis(Vector3.UP.cross(way).normalized(), way, Vector3.UP)
			var grown := ease(minf(k / 0.7, 1.0), 0.35)
			seal.global_transform = Transform3D(up.scaled(Vector3.ONE * maxf(grown, 0.05)), at)
			for i in letters.size():
				var own := clampf(k * 1.5 - i * 0.12, 0.0, 1.0)
				var turn := i * TAU / 5.0 + own * 2.6
				var far := (1.0 - own * own) * 1.9 + 0.05
				letters[i].global_transform = Transform3D(up.rotated(way, turn * 2.0).scaled(Vector3.ONE * (0.65 * sin(own * PI) + 0.02)), at + (up.x * cos(turn) + up.z * sin(turn)) * far)
		place.call(0.0)
		var t := seal.create_tween()
		t.tween_method(place, 0.0, 1.0, a.windup)
		t.tween_property(Fx.mat(seal), "shader_parameter/fade", 0.0, 0.12)
		t.tween_callback(seal.queue_free)
		for l in letters:
			t.tween_callback(l.queue_free)


func _on_release(u: Unit, a: Ability, dir: Vector2, big: bool) -> void:
	var v: UnitView = views[u.id]
	v.release(a)
	sounds.cue(Cues.RELEASE.get(a.id, []), v.position)
	var hue: Color = HUE.get(u.key, Color.WHITE)
	var yaw := atan2(-dir.x, -dir.y)
	var chest := v.chest()
	var own := u == me
	match a.id:
		"doorsteel":
			if big:
				var p := v.position + Vector3(dir.x, 0, dir.y) * 2.3
				fx.shatter(p, 0.9, Color(1.0, 0.55, 0.22), yaw, true)
				if own:
					shake(0.45)
			if own:
				kick([Vector2(0.9, 0.0), Vector2(-0.9, 0.1), Vector2(0.0, -1.3)][u.swing - 1])
		"ember_knife":
			fx.flash(v.muzzle(), Color(1.0, 0.55, 0.25), 1.6, 4.0, 0.14)
		"cinder_dash", "last_debt":
			fx.dust(v.position + Vector3(0, 0.2, 0), 16, 1.4, 3.5)
			_trail(v, Color(1.0, 0.45, 0.18))
			if a.id == "last_debt":
				fx.flash(chest, hue, 1.8, 5.0, 0.2)
				fx.curtain(v.position, yaw, a.reach, 1.5, Color(1.0, 0.36, 0.10), Color(1.0, 0.85, 0.5), a.reach / a.speed, 0.9)
				# The whole line of the rush catches fire behind the runner.
				for i in 5:
					var spot := v.position + Vector3(dir.x, 0, dir.y) * (1.2 + i * 2.4)
					fx.create_tween().tween_callback(func() -> void:
						if Field.clearance(Vector2(spot.x, spot.z)) < 0.3:
							return
						fx.scorch(spot, 1.7, Color(1.0, 0.45, 0.16), 3.0, 0.15)
						fx.burst(spot, Color(1.0, 0.5, 0.18), 10, 5.0, 0.10, 0.6, Vector3.UP, 40.0, 2.0)).set_delay(0.03 + i * 2.4 / a.speed)
				if own:
					shake(0.4)
		"clear_the_hall":
			var round := a.arc >= 360.0
			if round:
				fx.ring(v.position, a.reach, hue, 0.45)
			# The wind of it peels the dust off the floor along the whole sweep.
			for i in (12 if round else 5):
				var turn := yaw + (i * TAU / 12.0 if round else lerpf(-1.0, 1.0, i / 4.0))
				var way := Vector3(-sin(turn), 0, -cos(turn))
				fx.dust(v.position + way * a.reach * 0.75, 7, 1.7, 4.5)
				fx.burst(v.position + way * a.reach * 0.7 + Vector3(0, 0.4, 0), hue, 8, 10.0, 0.10, 0.4, way + Vector3(0, 0.25, 0), 25.0)
			fx.flash(v.position + Vector3(dir.x * 2.5, 1.0, dir.y * 2.5), hue, 4.0, 8.0)
			if own:
				shake(0.55)
				kick(Vector2(2.2, 0.2))
		"soldier_hit":
			fx.slash(v.position + Vector3(0, 1.05, 0), yaw, a.reach, 100.0, Color(0.9, 0.88, 0.8, 0.5), 0.2)
		"breach":
			fx.scar(v.position + Vector3(dir.x, 0, dir.y) * 0.6, 1.5, Color(1.0, 0.55, 0.22), yaw)
			fx.dust(v.position + Vector3(0, 0.2, 0), 20, 1.7, 4.5)
			_trail(v, hue)
		"hunters_roll":
			fx.dust(v.position + Vector3(0, 0.2, 0), 10, 1.0, 2.5)
		"longbow", "heartseeker", "thornstorm":
			fx.burst(v.muzzle(), hue, 6 if a.basic else 18, 3.0, 0.07, 0.25, Vector3(dir.x, 0.1, dir.y), 30.0)
			if a.id == "heartseeker":
				fx.flash(chest, hue, 3.0, 5.0)
				if own:
					shake(0.3)
			if a.id == "thornstorm":
				for i in 5:
					var h := v.muzzle()
					fx.beam(h, h + Vector3(dir.x * 3.0 + i * 0.3 - 0.6, 11.0, dir.y * 3.0), 0.1, hue, 0.4)
		"tower_shot":
			fx.flash(v.muzzle(), Figure.GLOW[u.team], 3.0, 7.0)
		"arcane_bolt":
			fx.flash(v.muzzle(), hue, 1.4, 3.5, 0.14)
		"unmaking_lance":
			fx.flash(v.muzzle(), hue, 5.0, 8.0, 0.3)
			fx.burst(v.muzzle(), hue, 24, 6.0, 0.12, 0.4, Vector3(dir.x, 0, dir.y), 40.0)
			if own:
				shake(0.35)
		"wick_spark":
			fx.flash(v.muzzle(), hue, 1.4, 3.5, 0.14)
		"searing_light":
			fx.flash(v.muzzle(), hue, 4.0, 7.0, 0.3)
			fx.burst(v.muzzle(), hue, 20, 5.0, 0.12, 0.4, Vector3(dir.x, 0.2, dir.y), 50.0)
		"pactlash":
			# The chain itself is the blade: its end runs along the sweep.
			var back := v.cut
			var half := deg_to_rad(a.arc) * 0.6
			var c := Chain.make(v.muzzle, v.muzzle, hue)
			c.to = func() -> Vector3:
				# It whips across, cracks at the end and is dragged home.
				var k := ease(clampf(c.age / 0.17, 0.0, 1.0), 0.6)
				var turn := yaw + lerpf(-half, half, 1.0 - k if back else k)
				var far := a.reach * (0.6 + 0.4 * sin(minf(k, 0.75) / 0.75 * PI * 0.5))
				var side := Vector3(cos(turn), 0, -sin(turn)) * (1.0 if back else -1.0)
				c.curl = side * -1.1 * (1.0 - k) + Vector3(0, 0.35 * (1.0 - k), 0)
				var spent := smoothstep(0.17, 0.27, c.age)
				c.sag = 0.45 * spent
				return v.position + Vector3(-sin(turn) * far, lerpf(lerpf(1.35, 0.85, k), 0.15, spent), -cos(turn) * far)
			c.left = 0.27
			add_child(c)
			fx.slash(v.position + Vector3(0, 1.1, 0), yaw, a.reach, a.arc * (1.3 if big else 1.0), Color(hue, 0.30 if big else 0.16), 0.26 if big else 0.18, back)
			if big:
				fx.flash(v.position + Vector3(dir.x * 3.0, 1.1, dir.y * 3.0), hue, 3.0, 6.0)
		"debt_collector":
			fx.flash(v.muzzle(), hue, 2.0, 4.0, 0.14)
	if own and a.basic:
		_punch = maxf(_punch, 0.5)
	if own and KICK.has(a.id):
		var to: Vector2 = KICK[a.id]
		kick(Vector2(-to.x if v.cut else to.x, to.y))


## A call stands on the ground as a pillar of light everyone on the team can see.
func _mark_plea(p: World.Plea) -> void:
	var hue := Color(1.0, 0.72, 0.30) if not p.fall_back else Color(0.45, 0.85, 1.0)
	var at := Vector3(p.at.x, 0.05, p.at.y)
	pinged = {"at": p.at, "born": world.time, "hue": hue}
	fx.beam(at + Vector3(0.05, 9.0, 0), at, 0.45, hue, 1.6)
	for i in 3:
		fx.create_tween().tween_callback(fx.ring.bind(at, 2.4, hue, 0.7)).set_delay(i * 0.35)
	sounds.ear("ward_rise" if p.fall_back else "objective", -10.0, 0.8 if p.fall_back else 1.5)


## A hook that caught nothing comes home.
func _reel(c: Chain, at: Vector3) -> void:
	c.to = func() -> Vector3: return at
	c.let_go()


## She throws the chain ahead and rides it, over whatever stands between.
func _swing(u: Unit, to: Vector2) -> void:
	var v: UnitView = views[u.id]
	var hold := Vector3(to.x, 4.2, to.y)
	var c := Chain.make(v.muzzle, func() -> Vector3: return hold, HUE[u.key], true)
	c.until = func() -> bool: return u.dash_left <= 0.0 or not u.alive
	add_child(c)
	v.leap(maxf(u.pos.distance_to(to) / u.dash_speed, 0.05), 2.4)
	fx.dust(v.position + Vector3(0, 0.2, 0), 14, 1.2, 3.0)
	_trail(v, HUE[u.key])


## The chain stays on a body for as long as it is being pulled.
func _haul(t: Unit, by: Unit) -> void:
	var held: UnitView = views[t.id]
	var hand: UnitView = views[by.id]
	var c := Chain.make(hand.muzzle, held.chest, HUE.get(by.key, Color.WHITE), true)
	c.until = func() -> bool: return t.dash_left <= 0.0 or not t.alive or not by.alive
	c.left = 1.0
	add_child(c)
	_trail(held, HUE.get(by.key, Color.WHITE))
	fx.dust(held.position + Vector3(0, 0.2, 0), 12, 1.2, 2.5)
	sounds.at("chain_pull", held.position, 0.0)
	if t == me or by == me:
		shake(0.45)


## A run of light behind someone who charges.
func _trail(v: UnitView, hue: Color) -> void:
	var p := Fx.particles("spark", 40, 0.35, 0.3, hue, 1.6)
	var m := p.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.5
	m.gravity = Vector3.ZERO
	p.position.y = 1.0
	v.add_child(p)
	var w := Wake.make(v, hue)
	add_child(w)
	w.create_tween().tween_property(w, "running", false, 0.0).set_delay(0.36)
	var t := p.create_tween()
	t.tween_property(p, "emitting", false, 0.0).set_delay(0.36)
	t.tween_callback(p.queue_free).set_delay(0.54)


func _on_burst(z: World.Zone) -> void:
	var a := z.ability
	var at := Vector3(z.pos.x, 0.05, z.pos.y)
	var hue: Color = HUE.get(world.unit(z.owner).key if world.unit(z.owner) else "", Color.WHITE)
	var near := me.pos.distance_to(z.pos)
	if a.id != "lantern_light" or z.strikes == a.strikes - 1:
		sounds.cue(Cues.LAND.get(a.id, []), at)
	if z.strikes > 0 and a.heal <= 0.0 and _zones.has(z.id):
		# The warning refills for the next burst.
		var m: MeshInstance3D = _zones[z.id]
		m.create_tween().tween_property(Fx.mat(m), "shader_parameter/fill", 1.0, 0.4).from(0.0)
	match a.id:
		"binding_glyph":
			fx.ring(at, a.radius, hue)
			fx.spikes(at, a.radius, Color(0.42, 0.22, 0.78), 9, 0.35, 1.7, true)
			fx.burst(at, hue, 34, 7.0, 0.14, 0.6, Vector3.UP, 40.0, 5.0)
			fx.flash(at + Vector3(0, 1, 0), hue, 5.0, 8.0, 0.3)
		"unmaking_word":
			fx.ring(at, a.radius * 1.2, hue, 0.7)
			fx.wall(at, a.radius * 1.15, 3.6, Color(0.42, 0.16, 0.95), Color(0.95, 0.80, 1.0), 0.75)
			fx.scorch(at, a.radius * 1.12, Color(0.62, 0.30, 1.0), 6.0, 0.25)
			fx.spikes(at, a.radius * 0.8, Color(0.38, 0.16, 0.74), 16, 0.7, 3.6, true)
			fx.burst(at, hue, 70, 13.0, 0.22, 0.9, Vector3.UP, 60.0, 7.0)
			fx.flash(at + Vector3(0, 2, 0), hue, 6.0, 13.0, 0.4)
			shake(0.85, at)
		"lantern_light":
			# The first pulse lights the lantern; the rest keep it burning.
			if z.strikes == a.strikes - 1:
				var lit := _light_circle(at, a.radius, hue, 0.42 * a.strikes)
				if a.tag == "follow":
					_carry(lit, z)
			fx.ring(at, a.radius, hue, 0.5)
			fx.burst(at + Vector3(0, 0.2, 0), hue, 14, 3.0, 0.1, 0.8, Vector3.UP, 60.0, -2.0)
		"covenant_severed":
			# Chains leap from the rim and close on the middle.
			for i in 9:
				var way := Vector3(cos(i * TAU / 9.0), 0, sin(i * TAU / 9.0))
				var rim := at + way * a.radius
				var c := Chain.make(func() -> Vector3: return rim, func() -> Vector3: return rim, hue, true)
				c.to = func() -> Vector3:
					var k := clampf(c.age / 0.26, 0.0, 1.0)
					return rim.lerp(at + Vector3(0, 1.3, 0), k) + Vector3(0, sin(k * PI) * 1.6, 0)
				c.left = 0.85
				add_child(c)
			fx.ring(at, a.radius, hue, 0.6)
			fx.scorch(at, a.radius * 1.1, hue, 5.0, 0.2)
			fx.wall(at, a.radius, 1.7, Color(0.85, 0.16, 0.45), Color(1.0, 0.75, 0.85), 0.5)
			fx.spikes(at, a.radius, Color(0.20, 0.19, 0.22), 16, 0.7, 0.9)
			fx.burst(at, hue, 60, 10.0, 0.18, 0.8, Vector3.UP, 60.0, 7.0)
			fx.flash(at + Vector3(0, 1.5, 0), hue, 8.0, 13.0, 0.5)
			shake(0.7, at)
		"bramble":
			fx.briars(at, a.radius, Color(0.40, 0.33, 0.15), 24, a.linger)
			fx.dust(at, 16, 1.4, 3.0)
			fx.burst(at, hue, 16, 5.0, 0.08, 0.5, Vector3.UP, 50.0)
		"thornstorm":
			for i in 7:
				var k := i * 2.399 + z.strikes
				var r := a.radius * sqrt((i + 0.5) / 7.0)
				var p := at + Vector3(cos(k) * r, 0, sin(k) * r)
				fx.beam(p + Vector3(-2.2, 10.0, 0), p, 0.10, hue, 0.22)
				fx.burst(p, Color(0.85, 0.75, 0.5), 5, 5.0, 0.06, 0.35, Vector3.UP, 45.0, 14.0)
			if z.strikes == a.strikes - 1:
				fx.scorch(at, a.radius * 1.05, Color(0.45, 0.75, 0.22), 6.0, 0.3)
			fx.ring(at, a.radius, hue, 0.35)
			fx.dust(at, 12, 1.5, 4.5)
			shake(0.32, at)
		_:
			fx.ring(at, a.radius, hue, 0.5)
			fx.dust(at, 26, 2.2, 6.0)
			fx.spikes(at, a.radius * 0.8, Color(0.30, 0.28, 0.27), 12, 0.3, 0.7)
			shake(0.6 if near < 8.0 else 0.0, at)


## A lantern set down in the middle of its circle, with light that stays.
func _light_circle(at: Vector3, radius: float, hue: Color, seconds: float) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var flame := Fx.flame(1.5)
	flame.position.y = 0.5
	n.add_child(flame)
	var lamp := OmniLight3D.new()
	lamp.light_color = hue
	lamp.light_energy = 0.0
	lamp.omni_range = radius * 1.35
	lamp.position.y = 1.6
	n.add_child(lamp)
	var motes := Fx.particles("spark", 34, 1.1, 0.09, hue, 1.6)
	var m := motes.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = radius
	m.emission_ring_inner_radius = radius * 0.2
	m.emission_ring_height = 0.1
	m.gravity = Vector3(0, 1.4, 0)
	n.add_child(motes)
	var t := n.create_tween()
	t.tween_property(lamp, "light_energy", 2.6, 0.2)
	t.tween_interval(seconds - 0.4)
	t.tween_callback(func() -> void: motes.emitting = false)
	t.tween_property(lamp, "light_energy", 0.0, 0.4)
	t.parallel().tween_property(flame, "scale", Vector3.ONE * 0.01, 0.4)
	t.tween_interval(0.9)
	t.tween_callback(n.queue_free)
	return n


## Keeps something on the ground under whoever carries the zone.
func _carry(n: Node3D, z: World.Zone) -> void:
	var by: UnitView = views[z.owner]
	var t := n.create_tween().set_loops()
	t.tween_callback(func() -> void:
		if by.u.alive:
			n.position = Vector3(by.position.x, n.position.y, by.position.z))
	t.tween_interval(0.015)


func _on_nova(u: Unit, a: Ability) -> void:
	var v: UnitView = views[u.id]
	var hue: Color = HUE[u.key]
	fx.ring(v.position, a.radius, hue, 0.6)
	if a.id == "returning_flame":
		# The fire comes back as a wall that rolls over friend and foe alike.
		var warm := Color(1.0, 0.42, 0.10)
		var white := Color(1.0, 0.86, 0.50)
		fx.wall(v.position, a.radius, 2.7, warm, white, 0.95)
		fx.wall(v.position, a.radius * 0.62, 1.5, warm, white, 0.7)
		fx.scorch(v.position, a.radius * 1.08, warm, 6.0, 0.75)
		fx.burst(v.position, hue, 70, 13.0, 0.13, 1.3, Vector3.UP, 85.0, -2.0)
		fx.flash(v.chest(), warm, 5.0, 18.0, 0.8)
		for f in world.champions:
			if f.team == u.team and f.alive and f.pos.distance_to(u.pos) < a.radius:
				fx.lift(views[f.id], hue, 46, 1.2)
		shake(0.6, v.position)
	elif a.id == "threshold":
		var ahead := Vector3(u.facing().x, 0, u.facing().y)
		var front := v.position + ahead * 1.5
		fx.door(front, atan2(ahead.x, ahead.z), 1.3, hue)
		fx.shatter(front, 0.5, hue)
		for f in world.champions:
			if f.team == u.team and f.alive and f.pos.distance_to(u.pos) < a.radius:
				fx.lift(views[f.id], hue)
		if u == me:
			shake(0.35)
			kick(Vector2(0, -0.9))
	elif a.id == "last_door":
		fx.shatter(v.position, 2.2, hue)
		fx.scorch(v.position, a.radius * 1.15, hue, 5.0, 0.18, 1.0)
		fx.palisade(v.position, a.radius * 0.82, 15, 1.5, hue)
		fx.burst(v.position, Color(1.0, 0.62, 0.28), 90, 15.0, 0.06, 0.8, Vector3.UP, 70.0, 14.0)
		# Dust along the ring of doors, never over the man in the middle.
		for i in 8:
			var way := Vector3(sin(i * TAU / 8.0), 0, cos(i * TAU / 8.0))
			fx.dust(v.position + way * a.radius * 0.8, 4, 1.4, 1.5)
		fx.flash(v.position + Vector3(0, 0.4, 0), hue, 3.0, 10.0, 0.3)
		shake(0.9, v.position)
	elif a.id == "break_the_seal":
		# Two chains whip a full turn and draw in.
		for side in 2:
			var c := Chain.make(v.muzzle, v.muzzle, hue, true)
			c.to = func() -> Vector3:
				var k := clampf(c.age / 0.34, 0.0, 1.0)
				var turn := v.figure.rotation.y + side * PI + k * TAU
				var far := a.radius * (1.0 - 0.7 * k * k)
				return v.position + Vector3(-sin(turn) * far, 0.9, -cos(turn) * far)
			c.left = 0.34
			add_child(c)
			fx.slash(v.position + Vector3(0, 0.9 + side * 0.15, 0), v.figure.rotation.y + side * PI, a.radius, 200.0, hue, 0.36)
		fx.dust(v.position, 24, 2.0, 5.0)
		fx.flash(v.chest(), hue, 3.5, 8.0, 0.3)
		if u == me:
			shake(0.4)
	elif a.id == "ash_veil":
		fx.burst(v.position + Vector3(0, 0.6, 0), Color(0.20, 0.17, 0.18, 0.5), 34, 6.0, 1.7, 0.9, Vector3.UP, 95.0, -0.6, "dust")
		fx.flash(v.chest(), Color(1.0, 0.45, 0.15), 4.0, 7.0, 0.3)
		fx.burst(v.chest(), Color(1.0, 0.55, 0.25), 34, 6.0, 0.08, 0.8, Vector3.UP, 120.0, 1.0)
	else:
		fx.lift(v, hue, 40, 0.9)
		for f in world.champions:
			if f != u and f.team == u.team and f.alive and f.pos.distance_to(u.pos) < a.radius:
				fx.lift(views[f.id], hue)


func _on_hit(d: Dictionary) -> void:
	var v: UnitView = views[d.unit.id]
	var by: Unit = d.by
	var a: Ability = d.ability
	if a == null or by == null:
		return
	var from := Vector3(by.pos.x, 0, by.pos.y)
	var heavy: bool = d.big or not a.basic
	v.hit(from, heavy, float(d.amount) / v.u.max_hp)
	var at := v.chest()
	if v.u.is_structure():
		at = v.position + (from - v.position).normalized() * v.u.radius + Vector3(0, 1.4, 0)
	var hue: Color = HUE.get(by.key, Color.WHITE)
	var near := at.distance_squared_to(camera.position) < 900.0 if camera else false
	if near:
		var dir := (at - from).normalized()
		fx.burst(at, hue, 20 if heavy else 9, 8.0 if heavy else 5.0, 0.09, 0.32, dir + Vector3(0, 0.4, 0), 50.0)
		if by.is_champion() or v.u == me:
			fx.flash(at, hue, 1.3 if heavy else 0.6, 4.0, 0.14)
	if heavy and by.is_champion() and v.u.is_champion() and (a.shape != Ability.Shape.ZONE or float(d.amount) > v.u.max_hp * 0.07):
		# The heavier the blow, the longer both bodies hang on it.
		var stop := clampf(0.06 + float(d.amount) / v.u.max_hp * 0.5, 0.08, 0.16)
		v.figure.bite(stop)
		if a.shape == Ability.Shape.ARC and views.has(by.id):
			(views[by.id] as UnitView).figure.bite(stop * 0.85)
			if by == me:
				_punch = 1.0
		if near:
			fx.sparks(at, (at - from).normalized(), hue)
	if a.id == "last_debt" and near:
		# The debt is cut into the air as a cross.
		var side := (at - from).normalized().cross(Vector3.UP)
		for tilt: float in [1.0, -1.0]:
			var arm := side * 2.6 + Vector3(0, 1.9 * tilt, 0)
			fx.beam(at - arm, at + arm, 0.16, Color(1.0, 0.5, 0.25), 0.4)
		fx.ring(v.position, 3.0, Color(1.0, 0.5, 0.25), 0.4)
		fx.flash(at, Color(1.0, 0.5, 0.25), 2.6, 7.0, 0.22)
	var loud := 0.0 if by == me or v.u == me else -9.0
	sounds.cue(Cues.hit(by, a, v.u), at, loud)
	if (by == me or v.u == me) and not v.u.is_structure():
		# Under every blow of yours, or on you, there is weight you feel more than hear.
		sounds.at("blow_heavy_" if heavy else "blow_light_", at, -3.0 if heavy else -8.0)
	if v.u == me:
		shake(clampf(float(d.amount) / me.max_hp * 4.0, 0.08, 0.7))


func _on_death(u: Unit, by: Unit) -> void:
	var v: UnitView = views[u.id]
	var blow := Vector3.ZERO
	if by and not u.is_structure() and u.kind != Unit.Kind.COLOSSUS:
		# The dead go the way they were struck. Heavy iron sends small soldiers flying.
		var way := Vector3(u.pos.x - by.pos.x, 0, u.pos.y - by.pos.y).normalized()
		var hard := {"oathwarden": 1.0, "chainbound": 0.7, "ashrunner": 0.45}.get(by.key, 0.35) as float
		blow = way * lerpf(1.5, 6.5, hard) + Vector3(0, 5.0 * hard, 0) if not u.is_champion() else way * lerpf(2.0, 5.0, hard) + Vector3(0, 2.0 * hard, 0)
	if by and u.kind == Unit.Kind.TOWER:
		# Away from the player and a little to the side, so they see it go.
		blow = Vector3(u.pos.x - me.pos.x, 0, u.pos.y - me.pos.y).normalized().rotated(Vector3.UP, 0.7 if u.pos.x < me.pos.x else -0.7)
		v.came_down.connect(func(at: Vector3) -> void:
			shake(1.0, at)
			sounds.at("blow_heavy_", at, 4.0, 0.7)
			sounds.at("colossus_slam", at, 2.0, 0.75), CONNECT_ONE_SHOT)
	elif u.kind == Unit.Kind.CORE:
		v.came_down.connect(func(at: Vector3) -> void:
			shake(0.7, at)
			sounds.at("colossus_slam", at, 3.0, 0.8))
	v.fall(blow)
	if u.is_champion():
		sounds.at("death_champion", v.position, 0.0, 0.9 if u.key == "oathwarden" else 1.1)
		fx.burst(v.chest(), Figure.GLOW[u.team], 40, 5.0, 0.16, 1.2, Vector3.UP, 60.0, -2.0)
		return
	if u.is_structure():
		return
	sounds.at("death_minion", v.position, -12.0)
	# The dead stay a moment after the World forgets them.
	views.erase(u.id)
	_ghosts.append(v)
	get_tree().create_timer(4.0, false).timeout.connect(func() -> void:
		_ghosts.erase(v)
		v.queue_free())
