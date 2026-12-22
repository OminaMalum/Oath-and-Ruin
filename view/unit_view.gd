class_name UnitView
extends Node3D
## One unit on screen. Reads the simulation, never writes to it.

const FLASH_TIME := 0.10

var u: Unit
## Flips with every knife stroke, so left and right take turns.
var cut := false
var figure: Figure
var mine := false
var fx: Fx
var sounds: Sounds
var height := 2.0

var _yaw := 0.0
var _vel := Vector2.ZERO
var _flash_t := 0.0
var _bow_t := 0.0
var _bow_lead := 0.0
var _bubble: MeshInstance3D
var _aura: MeshInstance3D
var _mark: MeshInstance3D
var _stars: Node3D
var _ward: Node3D
var _embers: Node3D
var _recall: Node3D
var _heart: MeshInstance3D
var _stone: Node3D
var _step_t := 0.0
var _gone := -1.0
var _heal_ready := true
var _combo := 0
var _combo_t := 0.0
var _stunned := false
var _reel_t := 0.0
var _knock := Vector3.ZERO  ## How far a blow has moved the body off its spot.
var _knock_v := Vector3.ZERO
var _shove := Vector3.ZERO  ## What is left of the blow that killed it.
var _scrape: GPUParticles3D
var _leap := 1.0  ## Share of a jump that is done.
var _leap_time := 1.0
var _leap_high := 0.0
static var _white: ShaderMaterial

## Something heavy put its foot down.
signal stepped(at: Vector3)


static func make(unit: Unit, effects: Fx, audio: Sounds) -> UnitView:
	var v := UnitView.new()
	v.u = unit
	v.fx = effects
	v.sounds = audio
	v._build()
	return v


func _build() -> void:
	_yaw = u.yaw
	position = Vector3(u.pos.x, 0, u.pos.y)
	if u.is_structure():
		_build_structure()
		return
	figure = Figure.make(u.key, u.team, u.is_champion())
	figure.rotation.y = _yaw
	add_child(figure)
	height = 1.95 * float(Figure.SCALE[u.key])
	if u.is_champion():
		# A soft circle of the team's colour, so allegiance reads in a brawl.
		_aura = Fx.mark(0.85, Color(Figure.GLOW[u.team], 0.55), 3)
		_aura.position.y = 0.04
		add_child(_aura)


func _build_structure() -> void:
	_stone = MeshInstance3D.new()
	(_stone as MeshInstance3D).mesh = Stage.piece("tower" if u.kind == Unit.Kind.TOWER else "core")
	add_child(_stone)
	var mesh := (_stone as MeshInstance3D).mesh
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) == Stage.glow(Color(0.75, 0.62, 1.0)):
			(_stone as MeshInstance3D).set_surface_override_material(i, Stage.gem(Figure.GLOW[u.team], 1.2))
	_heart = MeshInstance3D.new()
	_heart.mesh = Stage.piece("crystal" if u.kind == Unit.Kind.TOWER else "heart")
	var c := Figure.GLOW[u.team]
	_heart.material_override = Stage.gem(c, 1.8)
	_heart.position.y = 7.6 if u.kind == Unit.Kind.TOWER else 4.1
	add_child(_heart)
	height = 9.2 if u.kind == Unit.Kind.TOWER else 7.4
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 1.6
	l.omni_range = 9.0
	l.position = _heart.position
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	add_child(l)
	if u.kind == Unit.Kind.TOWER:
		for turn in 4:
			var b := Stage.cloth(u.team, Vector2(0.95, 3.0))
			var a := turn * PI / 2 + PI / 4 * 0.0
			b.position = Vector3(sin(a) * 1.5, 5.4, cos(a) * 1.5)
			b.rotation.y = a
			add_child(b)


func show_ring(on: bool) -> void:
	_aura.visible = on


# --- Every frame ------------------------------------------------------------

func tick(alpha: float, delta: float) -> void:
	if _gone >= 0.0:
		_gone += delta
		if not u.is_champion() and not u.is_structure() and _gone > 2.6:
			position.y -= delta * 0.5
		elif _shove != Vector3.ZERO:
			_shove.y -= 16.0 * delta
			position += _shove * delta
			if position.y <= 0.0:
				if _shove.y < -3.0:
					fx.dust(Vector3(position.x, 0.2, position.z), 8, 1.1, 2.0)
				position.y = 0.0
				_shove = Vector3(_shove.x, 0.0, _shove.z).move_toward(Vector3.ZERO, delta * 14.0)
		if figure:
			figure.stride(Vector2.ZERO, delta)
		_shine(delta)
		return
	if u.is_structure():
		_heart.rotation.y += delta * (0.7 if u.acting == null else 5.0)
		_heart.position.y += sin(Time.get_ticks_msec() * 0.0015) * delta * 0.18
		_shine(delta)
		return
	var p := u.last_pos.lerp(u.pos, alpha)
	var was := position
	position = Vector3(p.x, _air(delta), p.y)
	var moved := Vector2(position.x - was.x, position.z - was.z) / maxf(delta, 0.0001)
	if moved.length() < 40.0:
		_vel = _vel.lerp(moved, 1.0 - exp(-14.0 * delta))
	_yaw = lerp_angle(_yaw, u.yaw, 1.0 - exp((-30.0 if mine else -13.0) * delta))
	figure.rotation.y = _yaw
	# World velocity into the figure's right and forward.
	var fwd := Vector2(-sin(_yaw), -cos(_yaw))
	var right := Vector2(-fwd.y, fwd.x)
	figure.stride(Vector2(_vel.dot(right), _vel.dot(fwd)) if u.dash_left <= 0.0 else Vector2.ZERO, delta)
	var dt := minf(delta, 0.04)
	_knock_v += (-_knock * 120.0 - _knock_v * 17.0) * dt
	_knock += _knock_v * dt
	figure.position = _knock
	_bow(delta)
	_combo_t -= delta
	_reel_t -= delta
	_steps(delta)
	if u.key == "oathwarden":
		_drag_iron()
	_status(delta)
	_shine(delta)


## Carries the body through the air. The simulation stays flat.
func leap(seconds: float, high: float) -> void:
	_leap = 0.0
	_leap_time = seconds
	_leap_high = high


func _air(delta: float) -> float:
	if _leap >= 1.0:
		return 0.0
	_leap = minf(1.0, _leap + delta / _leap_time)
	if _leap >= 1.0:
		fx.dust(Vector3(position.x, 0.2, position.z), 12, 1.2, 2.5)
	return sin(_leap * PI) * _leap_high


func _bow(delta: float) -> void:
	if not figure.posture.archer:
		return
	var a := u.acting
	var using := a != null and a.clip == "bow"
	if using and not u.act_released:
		_bow_t += delta
		figure.posture.draw = clampf(_bow_t / maxf(_bow_lead, 0.01), 0.0, 1.0)
		figure.arrow.visible = true
	else:
		figure.posture.draw = move_toward(figure.posture.draw, 0.0, delta * 14.0)
		figure.arrow.visible = u.keen_t > 0.0 and using
	var up := 1.0 if using or _bow_t > 0.0 else 0.0
	if not using:
		_bow_t = maxf(0.0, minf(_bow_t, 0.25) - delta)
	figure.posture.bow = move_toward(figure.posture.bow, up, delta * (9.0 if up > 0.0 else 5.0))


func _steps(delta: float) -> void:
	var s := _vel.length()
	if s < 1.0 or u.dash_left > 0.0 or not (u.is_champion() or u.kind == Unit.Kind.COLOSSUS):
		_step_t = 0.12
		return
	_step_t -= delta * s / 6.0
	if _step_t <= 0.0:
		_step_t += 0.32 if u.is_champion() else 0.5
		if u.is_champion():
			sounds.at("step_%d" % (randi() % 4), position, -14.0 if mine else -10.0, 0.85 if u.key == "oathwarden" else 1.05, 0.1)
		else:
			sounds.at("hit_heavy", position, -3.0, 0.38)
			fx.dust(position, 9, 1.6, 2.4)
			stepped.emit(position)


## The great blade is too heavy to carry, so on the run it cuts the floor.
func _drag_iron() -> void:
	if _scrape == null:
		_scrape = Fx.particles("spark", 26, 0.32, 0.05, Color(1.0, 0.62, 0.25), 3.0)
		_scrape.one_shot = false
		_scrape.local_coords = false
		_scrape.emitting = false
		_scrape.top_level = true
		add_child(_scrape)
	var tip: Vector3 = figure.blade(0)[1]
	_scrape.global_position = Vector3(tip.x, 0.08, tip.z)
	_scrape.emitting = tip.y < 0.55 and _vel.length() > 3.0 and u.acting == null and u.alive


func _status(delta: float) -> void:
	if figure and u.is_champion():
		var held := u.stun_t > 0.12 and u.dash_left <= 0.0
		if held and not _stunned:
			figure.act("broken", 1.0, 1.0, false, 1.0, true)
		elif _stunned and not held:
			figure.stop_act()
		_stunned = held
	_bubble = _keep(_bubble, u.shield > 0.0, func() -> Node3D:
		var b := Fx.bubble(0.95 if u.kind != Unit.Kind.COLOSSUS else 2.0, Color(1.0, 0.86, 0.5, 0.22 if mine else 0.42))
		b.position.y = height * 0.5
		return b)
	_mark = _keep(_mark, u.inscribed_t > 0.0 or u.quarry > 0, func() -> Node3D:
		var m := Fx.mark(0.9, Color(0.8, 0.6, 1.0, 0.6) if u.inscribed_t > 0.0 else Color(0.7, 0.95, 0.4, 0.6), 0)
		m.position.y = 0.06
		return m)
	_stars = _keep(_stars, u.stun_t > 0.0 or u.root_t > 0.0, func() -> Node3D:
		if u.stun_t > 0.0:
			var ring := Node3D.new()
			for i in 3:
				var s := MeshInstance3D.new()
				var q := PrismMesh.new()
				q.size = Vector3(0.12, 0.17, 0.05)
				q.material = Stage.glow(Color(1.0, 0.62, 0.18), 0.8)
				s.mesh = q
				s.position = Vector3(cos(i * TAU / 3), 0, sin(i * TAU / 3)) * 0.42
				ring.add_child(s)
			ring.position.y = height + 0.12
			return ring
		var r := Fx.mark(0.8, Color(0.85, 0.7, 1.0, 0.6), 4)
		r.position.y = 0.08
		return r)
	_ward = _keep(_ward, u.guard_t > 0.0, _ash if u.key == "ashrunner" and u.haste_t > 0.0 else _doors)
	_embers = _keep(_embers, u.ember_t > 0.0, _burning)
	if _ward and _ward.get_child_count() > 1:
		_ward.rotation.y += delta * 1.7
	if _stars and u.stun_t > 0.0:
		_stars.rotation.y += 0.12
	if _bubble:
		Fx.mat(_bubble).set_shader_parameter("fade", clampf(u.shield_t * 2.0, 0.0, 1.0))
	if _aura:
		Fx.mat(_aura).set_shader_parameter("fade", 2.2 if u.guard_t > 0.0 else (0.3 if mine else 1.0))


## Four doors of light that walk round a guarded body.
func _doors() -> Node3D:
	var n := Node3D.new()
	var c := Fx.leaf()
	for i in 4:
		var s := MeshInstance3D.new()
		s.mesh = c
		s.material_override = Fx.pane(Color(1.0, 0.78, 0.36, 0.25 if mine else 0.5))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := i * TAU / 4.0
		s.position = Vector3(sin(a), 0, cos(a)) * 1.05
		s.rotation.y = a
		n.add_child(s)
	n.position.y = height * 0.5
	n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.3).from(Vector3.ONE * 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return n


## Sparks that rise off a champion whose team holds an ember.
func _burning() -> Node3D:
	var p := Fx.particles("spark", 20, 0.9, 0.09, EmberView.HUE, 3.0)
	p.local_coords = false
	var m := p.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.55
	m.gravity = Vector3(0, 2.2, 0)
	p.position.y = 0.9
	return p


## Smoke that clings to a runner while it hides them.
func _ash() -> Node3D:
	var p := Fx.particles("dust", 22, 0.8, 1.2, Color(0.20, 0.17, 0.18, 0.34), 1.0)
	p.local_coords = false
	var m := p.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.6
	m.gravity = Vector3(0, 0.8, 0)
	p.position.y = 0.9
	var e := Fx.particles("spark", 16, 0.7, 0.07, Color(1.0, 0.5, 0.2), 3.0)
	e.local_coords = false
	var em := e.process_material as ParticleProcessMaterial
	em.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = 0.7
	em.gravity = Vector3(0, 1.6, 0)
	p.add_child(e)
	return p


func _keep(n: Node3D, want: bool, build: Callable) -> Node3D:
	if want and n == null:
		n = build.call()
		add_child(n)
	elif not want and n != null:
		n.queue_free()
		return null
	return n


func _shine(delta: float) -> void:
	if u.kind == Unit.Kind.COLOSSUS:
		figure.wear(1.0 - u.hp / u.max_hp)
	if _flash_t > 0.0:
		_flash_t -= delta
		_white.set_shader_parameter("x", 0.7)
		if _flash_t <= 0.0:
			_overlay(null)


func _overlay(m: Material) -> void:
	if figure:
		figure.overlay(m)
	elif _stone:
		(_stone as MeshInstance3D).material_overlay = m


# --- Events -----------------------------------------------------------------

func begin(a: Ability) -> void:
	if figure == null:
		_heart.create_tween().tween_property(_heart, "scale", Vector3.ONE * 1.35, a.windup).from(Vector3.ONE)
		return
	if a.clip == "bow":
		_bow_t = 0.001
		_bow_lead = a.windup
	var own := _own_move(a)
	_last_own = own
	if figure.has_clip(own):
		# Our own moves are posed to the ability's timing, so they run as they are.
		figure.act(own, a.windup, a.windup, false, 1.0, own in WHOLE or a.walk <= 0.4)
		_cut_air(own, a)
	elif a.clip != "bow":
		figure.act(a.clip, a.clip_at, a.windup)


var _last_own := ""


## Moves that take the whole body, so running legs never cut into them.
const WHOLE: Array[String] = ["doorsteel_3", "knives_4", "ember_knife", "ash_veil", "hunters_roll", "fold_step"]
## How many steps each basic attack has before it starts over.
const COMBO := {"twin_knives": ["knives", 4], "pactlash": ["lash", 2], "longbow": ["longbow", 2]}


func _own_move(a: Ability) -> String:
	if a.tag == "third_swing":
		return "%s_%d" % [a.id, maxi(u.swing, 1)]
	if a.id == "clear_the_hall" and a.arc >= 360.0:
		return "clear_round"
	if a.id == "arcane_bolt":
		cut = not cut
		return "arcane_bolt" if cut else "arcane_bolt_2"
	if World.CHAIN.has(a.id):
		cut = u.swing % 2 == 0
		return "%s_%d" % [COMBO[a.id][0], maxi(u.swing, 1)]
	if COMBO.has(a.id):
		_combo = _combo % int(COMBO[a.id][1]) + 1 if _combo_t > 0.0 else 1
		_combo_t = 1.6
		cut = _combo % 2 == 0
		return "%s_%d" % [COMBO[a.id][0], _combo]
	return a.id


## A weapon that swings draws its own path.
func _cut_air(clip: String, a: Ability) -> void:
	if not Figure.BLADE.has(u.key) or a.shape != Ability.Shape.ARC or not is_inside_tree():
		return
	for i in (Figure.BLADE[u.key] as Array).size():
		var s := Sweep.make(figure.blade.bind(i), Color(1.0, 0.86, 0.62) if u.key == "oathwarden" else Battle.HUE[u.key], a.windup)
		fx.add_child(s)


func release(a: Ability) -> void:
	if figure == null:
		_heart.create_tween().tween_property(_heart, "scale", Vector3.ONE, 0.18)
	elif figure.has_clip(_last_own) and u.is_champion():
		figure.follow_through(1.0)
	elif a.clip != "bow" and not u.is_champion():
		figure.follow_through(1.15)


func hauled() -> void:
	if figure and u.is_champion():
		figure.act("hauled", 1.0, 1.0, false, 1.0, true)


## The far end of a throw: the whole body goes the other way.
func heave() -> void:
	if figure and u.is_champion():
		figure.act("heave", 1.0, 1.0, false, 1.0, true)


func broken() -> void:
	if figure:
		figure.stop_act()


## `part` is the share of its health the blow took.
func hit(from: Vector3, heavy: bool, part := 0.1) -> void:
	if _white == null:
		_white = ShaderMaterial.new()
		_white.shader = Shader.new()
		_white.shader.code = "shader_type spatial; render_mode unshaded, blend_add, shadows_disabled; uniform float x = 1.0; void fragment() { float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5); ALBEDO = vec3(1.0, 0.86, 0.7) * (0.10 + f * 0.6) * x; }"
	# Your own body never whites out: you need to see it.
	if not mine and u.kind != Unit.Kind.COLOSSUS:
		_flash_t = FLASH_TIME * (1.4 if heavy else 1.0)
		_overlay(_white)
	if figure and u.kind != Unit.Kind.COLOSSUS:
		var d := (position - from).normalized().rotated(Vector3.UP, -_yaw)
		figure.posture.kick(Vector2(d.x, -d.z) * (6.5 if heavy else 3.0))
		if not heavy or not u.is_champion() or not u.alive or u.dash_left > 0.0:
			return
		# Every heavy blow moves the body it lands on. In the middle of a swing the
		# legs and the weapon carry on, so the swing can still be read.
		var weight := clampf(0.55 + part * 2.2, 0.6, 1.3)
		figure.posture.reel(Vector2(d.x, -d.z) * 11.0 * weight)
		_knock_v += (position - from).normalized() * Vector3(1, 0, 1) * (3.0 if mine else 5.0) * weight
		if _stunned or _reel_t > 0.0:
			return
		if u.acting == null or u.act_released:
			_reel_t = 0.55
			var side := "stagger_front" if d.z > 0.0 else "stagger_back"
			if absf(d.x) > absf(d.z):
				side = "stagger_right" if d.x < 0.0 else "stagger_left"
			figure.act(side, 1.0, 1.0)


func fall(blow := Vector3.ZERO) -> void:
	_gone = 0.0
	_shove = blow
	if _scrape:
		_scrape.emitting = false
	for n: Node3D in [_bubble, _mark, _stars, _aura]:
		if n:
			n.visible = false
	if figure:
		figure.die()
		return
	var top := position + Vector3(0, height * 0.6, 0)
	fx.flash(top, Figure.GLOW[u.team], 8.0, 16.0, 0.8)
	fx.burst(top, Figure.GLOW[u.team], 60, 14.0, 0.3, 1.4)
	fx.dust(position + Vector3(0, 0.5, 0), 40, 3.4, 5.0)
	var last := u.kind == Unit.Kind.CORE
	fx.add_child(Shards.make(position + _heart.position, Stage.gem(Figure.GLOW[u.team], 1.8), 34 if last else 16, 11.0 if last else 8.0, 1.0 if last else 0.6, 6.0 if last else 3.5))
	fx.add_child(Shards.make(position + Vector3(0, height * 0.45, 0), Stage.rock(), 22, 6.0, 0.7, 6.0 if last else 3.5))
	fx.ring(position, 9.0, Figure.GLOW[u.team], 0.8)
	if u.kind == Unit.Kind.CORE:
		# The match ends here, so the stone takes its time.
		fx.beam(top + Vector3(0.2, 30, 0), top, 2.0, Figure.GLOW[u.team], 1.6)
		for i in 5:
			get_tree().create_timer(0.25 + i * 0.28, false).timeout.connect(func() -> void:
				var p := position + Vector3(randf_range(-2, 2), randf_range(1, 6), randf_range(-2, 2))
				fx.burst(p, Figure.GLOW[u.team], 40, 11.0, 0.22, 1.2)
				fx.flash(p, Figure.GLOW[u.team], 5.0, 10.0, 0.3)
				fx.ring(position, 5.0 + i * 2.5, Figure.GLOW[u.team], 0.8))
	_heart.visible = false
	for c in get_children():
		if c is OmniLight3D or (c is MeshInstance3D and c != _stone):
			c.visible = false
	if last:
		# The ring drops, leans, and stays there as a ruin.
		var t := create_tween().set_parallel()
		t.tween_property(_stone, "position:y", -0.8, 1.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE).set_delay(0.35)
		t.tween_property(_stone, "rotation:z", 0.24, 1.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(0.35)
		t.tween_property(_stone, "rotation:x", -0.12, 1.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(0.35)
		t.chain().tween_callback(func() -> void: fx.dust(position + Vector3(0, 0.4, 0), 46, 4.2, 5.0))
	if u.kind == Unit.Kind.TOWER:
		var t := create_tween().set_parallel()
		t.tween_property(_stone, "position:y", -6.4, 1.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(_stone, "rotation:z", 0.16, 1.6).set_ease(Tween.EASE_IN)
		for i in 4:
			var r := MeshInstance3D.new()
			r.mesh = Stage.piece("rubble_a" if i % 2 else "rubble_b")
			r.position = Vector3(cos(i * 1.7) * 1.3, -1.0, sin(i * 1.7) * 1.3)
			r.rotation.y = i * 1.1
			r.scale = Vector3.ONE * 1.3
			add_child(r)
			r.create_tween().tween_property(r, "position:y", 0.0, 0.5).set_delay(0.9)


func revive() -> void:
	_gone = -1.0
	_shove = Vector3.ZERO
	_stunned = false
	position.y = 0.0
	position = Vector3(u.pos.x, 0, u.pos.y)
	_vel = Vector2.ZERO
	if _aura:
		_aura.visible = true
	if figure:
		figure.rise()
	fx.lift(self, Figure.GLOW[u.team], 40, 1.2)


## A great vow of size shows on the body.
func grow(k: float) -> void:
	figure.create_tween().tween_property(figure, "scale", figure.scale * k, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	height *= k


func recall(on: bool) -> void:
	_recall = _keep(_recall, on, func() -> Node3D:
		var m := Fx.mark(1.7, Color(Figure.GLOW[u.team], 0.9), 0)
		m.position.y = 0.07
		m.create_tween().tween_property(Fx.mat(m), "shader_parameter/fill", 1.0, 5.0).from(0.0)
		return m)


## Where shots leave from and land on.
func muzzle() -> Vector3:
	if u.is_structure():
		return position + Vector3(0, 7.6, 0)
	if figure:
		return figure.bone_at("hand_l" if u.key in ["thornwright", "lanternkeeper"] else "hand_r")
	return chest()


func chest() -> Vector3:
	return position + Vector3(0, minf(height * 0.62, 3.0), 0)
