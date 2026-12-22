class_name Fx
extends Node3D
## Every effect in the game, built from a few shapes: particles, ground marks,
## sweeps, streaks and flashes. Each frees itself when it is over.

const FIRE := Color(1.0, 0.5, 0.16)
const GOLD := Color(1.0, 0.78, 0.4)

static var _cache := {}


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://view/shaders/%s.gdshader" % name)
	m.set_shader_parameter("brush", load("res://assets/stage/tex/brush.jpg"))
	# A tween can only move a parameter that has been set once.
	for pair: Array in [["fill", 0.0], ["fade", 1.0], ["t", 0.0]]:
		m.set_shader_parameter(pair[0], pair[1])
	return m


static func soft() -> Texture2D:
	if not _cache.has("soft"):
		var g := Gradient.new()
		g.offsets = [0.0, 0.25, 1.0]
		g.colors = [Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)]
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 64
		t.height = 64
		_cache["soft"] = t
	return _cache["soft"]


## kind: "spark" adds light, "dust" does not.
static func _mote(kind: String) -> Material:
	if not _cache.has(kind):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if kind == "spark" else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = soft()
		m.disable_receive_shadows = true
		_cache[kind] = m
	return _cache[kind]


static func _ramp(c: Color, hot := 2.0) -> GradientTexture1D:
	var id := "ramp%s%.1f" % [c.to_html(), hot]
	if not _cache.has(id):
		var g := Gradient.new()
		g.offsets = [0.0, 0.15, 0.6, 1.0]
		g.colors = [Color(c.r * hot, c.g * hot, c.b * hot, 0), Color(c.r * hot, c.g * hot, c.b * hot, c.a), Color(c.r, c.g, c.b, c.a * 0.7), Color(c.r * 0.6, c.g * 0.4, c.b * 0.4, 0)]
		var t := GradientTexture1D.new()
		t.gradient = g
		t.use_hdr = true
		_cache[id] = t
	return _cache[id]


static func particles(kind: String, count: int, life: float, size: float, c: Color, hot := 2.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(1, count)
	p.lifetime = life
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = _mote(kind)
	p.draw_pass_1 = q
	var m := ParticleProcessMaterial.new()
	m.color_ramp = _ramp(c, hot)
	m.scale_min = 0.5
	m.scale_max = 1.3
	p.process_material = m
	p.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 9, 12))
	return p


static func flame(size := 1.0) -> Node3D:
	var root := Node3D.new()
	var f := particles("spark", 14, 0.7, 0.55 * size, Color(1.0, 0.42, 0.12, 0.6), 2.2)
	var m := f.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.13 * size
	m.gravity = Vector3(0, 2.6 * size, 0)
	m.direction = Vector3.UP
	m.spread = 12
	m.initial_velocity_min = 0.3
	m.initial_velocity_max = 0.8
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.7))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.15))
	var ct := CurveTexture.new()
	ct.curve = shrink
	m.scale_curve = ct
	f.preprocess = 1.0
	root.add_child(f)
	var e := particles("spark", 5, 1.8, 0.05 * size, FIRE, 4.0)
	var em := e.process_material as ParticleProcessMaterial
	em.gravity = Vector3(0.3, 1.0, 0)
	em.direction = Vector3.UP
	em.spread = 30
	em.initial_velocity_min = 0.4
	em.initial_velocity_max = 1.3
	em.turbulence_enabled = true
	em.turbulence_noise_strength = 1.0
	root.add_child(e)
	return root


# --- One-shots --------------------------------------------------------------

func _for(n: Node3D, at: Vector3, seconds: float) -> void:
	add_child(n)
	n.global_position = at
	get_tree().create_timer(seconds, false).timeout.connect(n.queue_free)


## Plays one of everything under the floor, so nothing stutters the first time.
func warm() -> void:
	var at := Vector3(0, -40, 0)
	burst(at, GOLD)
	dust(at)
	flash(at, GOLD)
	ring(at + Vector3(0, -1, 0), 2.0, Color.TRANSPARENT)
	slash(at, 0.0, 2.0, 90.0, GOLD)
	beam(at, at + Vector3(0, 0, 3), 0.2, GOLD)
	spikes(at, 2.0, Color.BLACK, 3, 0.1)


func burst(at: Vector3, c: Color, count := 18, speed := 5.0, size := 0.12, life := 0.5, dir := Vector3.UP, spread := 180.0, fall := 8.0, kind := "spark") -> void:
	var p := particles(kind, count, life, size, c, 3.0 if kind == "spark" else 1.0)
	p.one_shot = true
	p.explosiveness = 0.95
	var m := p.process_material as ParticleProcessMaterial
	m.direction = dir
	m.spread = spread
	m.initial_velocity_min = speed * 0.35
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, -fall, 0)
	m.damping_min = speed * 0.6
	m.damping_max = speed * 1.2
	_for(p, at, life + 0.2)
	p.emitting = true


func dust(at: Vector3, count := 10, size := 1.0, speed := 2.5) -> void:
	burst(at, Color(0.62, 0.55, 0.46, 0.34), count, speed, size, 0.9, Vector3.UP, 85.0, -0.4, "dust")


func flash(at: Vector3, c: Color, power := 3.0, reach := 6.0, seconds := 0.22) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = power
	l.omni_range = reach
	_for(l, at, seconds)
	l.create_tween().tween_property(l, "light_energy", 0.0, seconds)
	var s := particles("spark", 1, seconds, reach * 0.3, Color(c, 0.8), 2.0)
	s.one_shot = true
	s.explosiveness = 1.0
	(s.process_material as ParticleProcessMaterial).gravity = Vector3.ZERO
	_for(s, at, seconds + 0.1)
	s.emitting = true


static func mark(radius: float, c: Color, mode: int) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * radius * 2.12
	var m := shader("circle")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("radius", radius)
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func mat(n: MeshInstance3D) -> ShaderMaterial:
	return (n.mesh as PrimitiveMesh).material if n.mesh is PrimitiveMesh else n.material_override


func ring(at: Vector3, radius: float, c: Color, seconds := 0.45) -> void:
	var n := mark(radius, c, 2)
	_for(n, Vector3(at.x, 0.07, at.z), seconds)
	var t := n.create_tween().set_parallel()
	t.tween_property(mat(n), "shader_parameter/fill", 1.0, seconds).from(0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(mat(n), "shader_parameter/fade", 0.0, seconds).from(1.0).set_ease(Tween.EASE_IN)


## A sweep of `arc` degrees at the height of a weapon. flip swings the other way.
func slash(at: Vector3, yaw: float, reach: float, arc: float, c: Color, seconds := 0.24, flip := false, tilt := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var half := deg_to_rad(arc) * 0.5
	for i in 25:
		var k := i / 24.0
		var a := lerpf(-half, half, k)
		for r: float in [0.32, 1.0]:
			st.set_uv(Vector2(1.0 - k if flip else k, (r - 0.32) / 0.68))
			st.add_vertex(Vector3(-sin(a) * r * reach, 0, -cos(a) * r * reach))
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := shader("slash")
	m.set_shader_parameter("tint", c)
	n.material_override = m
	n.rotation = Vector3(0, yaw, tilt)
	_for(n, at, seconds)
	n.create_tween().tween_property(m, "shader_parameter/t", 1.0, seconds).from(0.12)


static func streak(length: float, width: float, c: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn: float in [0.0, PI / 2]:
		var s := Vector3(cos(turn), sin(turn), 0) * width
		var v := [-s, s, -s + Vector3(0, 0, length), s, s + Vector3(0, 0, length), -s + Vector3(0, 0, length)]
		var u := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for i in 6:
			st.set_uv(u[i])
			st.add_vertex(v[i])
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = shader("streak")
	(n.material_override as ShaderMaterial).set_shader_parameter("tint", c)
	return n


## A line of light from a to b that fades: lances, tower shots landing.
func beam(a: Vector3, b: Vector3, width: float, c: Color, seconds := 0.3) -> void:
	if a.distance_to(b) < 0.2:
		return
	var n := streak(a.distance_to(b), width, c)
	_for(n, b, seconds)
	n.look_at(b + (b - a), Vector3.UP)
	n.create_tween().tween_property(n.material_override, "shader_parameter/fade", 0.0, seconds).from(1.0)


static func bubble(radius: float, c: Color) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.4
	s.radial_segments = 32
	s.rings = 16
	var m := shader("bubble")
	m.set_shader_parameter("tint", c)
	s.material = m
	var n := MeshInstance3D.new()
	n.mesh = s
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Rising motes around someone: heals, levels, vows.
func lift(on: Node3D, c: Color, count := 26, seconds := 1.0) -> void:
	var p := particles("spark", count, seconds, 0.12, c, 3.0)
	p.one_shot = true
	p.explosiveness = 0.5
	var m := p.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 0.9
	m.emission_ring_inner_radius = 0.6
	m.emission_ring_height = 0.2
	m.gravity = Vector3(0, 3.0, 0)
	m.direction = Vector3.UP
	m.spread = 5
	m.initial_velocity_min = 0.4
	m.initial_velocity_max = 1.6
	on.add_child(p)
	p.emitting = true
	get_tree().create_timer(seconds + 1.0, false).timeout.connect(p.queue_free)


## Stone thorns or shards that jump out of the floor and sink again.
func spikes(at: Vector3, radius: float, c: Color, count: int, stay: float, tall := 1.3, magic := false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.11
	cone.height = 1.0
	cone.radial_segments = 5
	cone.rings = 1
	var m := ShaderMaterial.new()
	m.shader = load("res://view/shaders/spike.gdshader")
	m.set_shader_parameter("hue", c)
	m.set_shader_parameter("glow", 1.0 if magic else 0.0)
	cone.material = m
	mm.mesh = cone
	# Magic grows in clusters: one tall shard with two small ones at its root.
	var per := 3 if magic else 1
	mm.instance_count = count * per
	for i in count * per:
		var root := i / per
		var main := i % per == 0
		var a := root * 2.399
		var r := radius * sqrt((root + 0.5) / count) * 0.95
		var lean := Vector3(cos(a), 0, sin(a))
		var away := lean * randf_range(-0.5, 0.9) if main else Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * randf_range(0.7, 1.4)
		var up := (Vector3.UP * 1.5 + away).normalized()
		var h := tall * (randf_range(0.5, 1.1) if main else randf_range(0.25, 0.5))
		var side := up.cross(Vector3.FORWARD).normalized()
		var w := randf_range(0.8, 1.6) * (1.25 if magic else 1.0)
		mm.set_instance_transform(i, Transform3D(Basis(side * w, up * h, side.cross(up) * w), lean * r + up * h * 0.42))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	_for(n, at + Vector3(0, -tall, 0), stay + 0.45)
	var t := n.create_tween()
	t.tween_property(n, "position:y", at.y, 0.1).set_ease(Tween.EASE_OUT)
	t.tween_interval(stay)
	t.tween_property(n, "position:y", at.y - tall, 0.3).set_ease(Tween.EASE_IN)
