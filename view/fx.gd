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
	for pair: Array in [["fill", 0.0], ["fade", 1.0], ["t", 0.0], ["open", 1.0], ["heat", 1.0]]:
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


## Four torn puffs of smoke in one picture, so no two motes of dust match.
static func puff() -> Texture2D:
	if not _cache.has("puff"):
		var noise := FastNoiseLite.new()
		noise.seed = 5
		noise.frequency = 0.026
		noise.fractal_octaves = 4
		var img := Image.create(256, 256, true, Image.FORMAT_RGBA8)
		for y in 256:
			for x in 256:
				var q := Vector2((x % 128) - 63.5, (y % 128) - 63.5) / 63.5
				var n := noise.get_noise_2d(x * 1.0 + (x / 128) * 300.0, y * 1.0 + (y / 128) * 300.0)
				var body := smoothstep(1.0, 0.25, q.length() + n * 0.75)
				var lit := clampf(0.86 + n * 0.5 - q.y * 0.16, 0.0, 1.0)
				img.set_pixel(x, y, Color(lit, lit, lit, body * smoothstep(1.0, 0.8, q.length()) * clampf(0.75 + n * 0.8, 0.0, 1.0)))
		img.generate_mipmaps()
		_cache["puff"] = ImageTexture.create_from_image(img)
	return _cache["puff"]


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
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = 0.4
		m.distance_fade_max_distance = 3.5
		if kind == "dust":
			m.albedo_texture = puff()
			m.particles_anim_h_frames = 2
			m.particles_anim_v_frames = 2
			m.proximity_fade_enabled = true
			m.proximity_fade_distance = 0.5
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
	if kind == "dust":
		m.anim_offset_max = 1.0
		m.angle_min = -180.0
		m.angle_max = 180.0
		m.angular_velocity_min = -35.0
		m.angular_velocity_max = 35.0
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
	briars(at, 2.0, Color.BLACK, 3, 0.1)
	sparks(at, Vector3.UP, GOLD)
	shatter(at, 0.5, GOLD)
	wall(at, 2.0, 1.0, GOLD, GOLD, 0.1)
	scorch(at, 2.0, GOLD, 0.1)
	volley(at, 2.0, 3, 0.1, 0.1, 0.0)
	stamp(at, 1.0, GOLD, 0.2)
	door(at, 0.0, 0.1, GOLD)
	_for(plates(1.0, 1.0, GOLD), at, 0.5)
	_for(streak(1.0, 0.1, GOLD), at, 0.5)
	for m: Mesh in [arrow(), glyph()]:
		var n := MeshInstance3D.new()
		n.mesh = m
		_for(n, at, 0.5)
	var c := Chain.make(func() -> Vector3: return at, func() -> Vector3: return at + Vector3(0, 0, 2), GOLD, true)
	c.left = 0.2
	add_child(c)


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
	# Light stays with the spell that made it. It must not paint the walls behind.
	l.omni_range = reach * 0.62
	l.omni_attenuation = 1.4
	_for(l, at, seconds)
	l.create_tween().tween_property(l, "light_energy", 0.0, seconds)
	var s := particles("spark", 1, seconds, minf(reach * 0.22, 2.0), Color(c, 0.4), 1.3)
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


## A fan of hot splinters thrown on by a hard blow.
func sparks(at: Vector3, way: Vector3, c: Color) -> void:
	burst(at, Color(1.0, 0.72, 0.36), 26, 13.0, 0.055, 0.34, way + Vector3(0, 0.25, 0), 28.0, 16.0)
	burst(at, c.lightened(0.5), 8, 3.0, 0.22, 0.16)


## One iron door sunk to chest height, so it never blocks the view: hinge straps, a keyhole with light behind it.
func door(at: Vector3, yaw: float, stay: float, c: Color) -> void:
	var n := Node3D.new()
	for part: Array in [[Vector3(2.1, 1.35, 0.18), Vector3(0, 0.67, 0), false], [Vector3(2.2, 0.16, 0.27), Vector3(0, 1.12, 0), false], [Vector3(2.2, 0.16, 0.27), Vector3(0, 0.34, 0), false], [Vector3(0.2, 1.4, 0.24), Vector3(-1.0, 0.7, 0), false], [Vector3(0.2, 1.4, 0.24), Vector3(1.0, 0.7, 0), false],
			[Vector3(0.10, 0.30, 0.21), Vector3(0, 0.62, 0), true], [Vector3(0.18, 0.16, 0.21), Vector3(0, 0.80, 0), true]]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = part[0]
		b.material = Stage.glow(c, 1.6) if part[2] else _iron()
		m.mesh = b
		m.position = part[1]
		n.add_child(m)
	n.rotation.y = yaw
	_sprout(n, at, stay, 1.6, 0.1)


## Slabs of old iron that stand up out of the floor in a ring, then sink.
func palisade(at: Vector3, radius: float, count: int, stay: float, c: Color) -> void:
	var eye := get_viewport().get_camera_3d()
	for i in count:
		var a := i * TAU / count
		# Never a slab right before the lens: the player has to see the way out.
		if eye and eye.global_position.distance_to(at + Vector3(sin(a) * radius, 2.0, cos(a) * radius)) < 4.5:
			continue
		var n := Node3D.new()
		var tall := randf_range(1.7, 2.5)
		for part: Array in [[Vector3(1.15, tall, 0.16), Vector3(0, tall * 0.5, 0), false], [Vector3(1.22, 0.14, 0.22), Vector3(0, tall * 0.72, 0), false], [Vector3(1.22, 0.14, 0.22), Vector3(0, tall * 0.28, 0), false], [Vector3(0.10, 0.34, 0.18), Vector3(0, tall * 0.5, 0), true]]:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = part[0]
			b.material = Stage.glow(c, 3.0) if part[2] else _iron()
			m.mesh = b
			m.position = part[1]
			n.add_child(m)
		n.rotation = Vector3(randf_range(-0.10, 0.10), a, randf_range(-0.08, 0.08))
		_sprout(n, at + Vector3(sin(a), 0, cos(a)) * radius, stay + randf() * 0.25, tall + 0.2, 0.09 + 0.05 * randf())


static func _iron() -> StandardMaterial3D:
	if not _cache.has("iron"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/figures/surface_metal.png")
		m.albedo_color = Color(0.52, 0.49, 0.47)
		m.metallic = 0.35
		m.roughness = 0.55
		m.uv1_triplanar = true
		_cache["iron"] = m
	return _cache["iron"]


## Ground that stays broken for a while. A furrow runs along yaw, a star does not care.
func scar(at: Vector3, radius: float, c: Color, yaw := 0.0, furrow := false, stay := 3.5) -> void:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * radius * 2.0
	var m := shader("scar")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("seed", randf() * 50.0)
	m.set_shader_parameter("furrow", 1.0 if furrow else 0.0)
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.rotation.y = yaw
	_for(n, Vector3(at.x, 0.045 + randf() * 0.01, at.z), stay + 0.8)
	var t := n.create_tween()
	t.tween_property(m, "shader_parameter/open", 1.0, 0.12).from(0.25).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "shader_parameter/heat", 0.0, stay * 0.5).from(1.0)
	t.tween_interval(stay * 0.5)
	t.tween_property(m, "shader_parameter/fade", 0.0, 0.7)


## A ring mesh one unit wide whose UV.y climbs. The wall shader gives it its size.
static func _hoop() -> ArrayMesh:
	if not _cache.has("hoop"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const ROUND := 72
		const HIGH := 4
		for i in ROUND + 1:
			for j in HIGH + 1:
				var a := i * TAU / ROUND
				st.set_uv(Vector2(float(i) / ROUND, float(j) / HIGH))
				st.add_vertex(Vector3(cos(a), 0, sin(a)))
		for i in ROUND:
			for j in HIGH:
				var k := i * (HIGH + 1) + j
				for v: int in [k, k + 1, k + HIGH + 1, k + 1, k + HIGH + 2, k + HIGH + 1]:
					st.add_index(v)
		_cache["hoop"] = st.commit()
	return _cache["hoop"]


## Fire that stands up and rolls out from `from` to `radius`, then tears apart.
func wall(at: Vector3, radius: float, tall: float, c: Color, core: Color, seconds := 0.7, from := 0.1) -> void:
	var m := shader("wall")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("core", core)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("tall", tall)
	m.set_shader_parameter("seed", randf())
	var n := MeshInstance3D.new()
	n.mesh = _hoop()
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-radius, 0, -radius), Vector3(radius * 2.0, tall, radius * 2.0))
	_for(n, Vector3(at.x, 0.02, at.z), seconds + 0.1)
	var t := n.create_tween().set_parallel()
	t.tween_property(m, "shader_parameter/open", 1.0, seconds * 0.8).from(from).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "shader_parameter/tall", tall, seconds * 0.3).from(tall * 0.3)
	t.tween_property(m, "shader_parameter/fade", 0.0, seconds * 0.45).from(1.0).set_delay(seconds * 0.55)


## A straight curtain of fire that runs ahead along yaw and burns out.
func curtain(at: Vector3, yaw: float, length: float, tall: float, c: Color, core: Color, run: float, seconds: float) -> void:
	var m := shader("wall")
	for pair: Array in [["tint", c], ["core", core], ["line", length], ["tall", tall], ["seed", randf()], ["fade", 1.0]]:
		m.set_shader_parameter(pair[0], pair[1])
	var n := MeshInstance3D.new()
	n.mesh = _hoop()
	n.material_override = m
	n.rotation.y = yaw
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-1, 0, -length), Vector3(2, tall, length))
	_for(n, Vector3(at.x, 0.02, at.z), seconds + 0.1)
	var t := n.create_tween().set_parallel()
	t.tween_property(m, "shader_parameter/open", 1.0, run).from(0.05)
	t.tween_property(m, "shader_parameter/tall", tall * 0.5, seconds).from(tall).set_ease(Tween.EASE_IN)
	t.tween_property(m, "shader_parameter/fade", 0.0, seconds - run).from(1.0).set_delay(run)


## The burned floor a great spell leaves behind. It cools, then goes.
func scorch(at: Vector3, radius: float, c: Color, stay := 5.0, grow := 0.4, hollow := 0.0) -> void:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * radius * 2.0
	var m := shader("scorch")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("hollow", hollow)
	m.set_shader_parameter("seed", randf())
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_for(n, Vector3(at.x, 0.05 + randf() * 0.008, at.z), stay + 0.9)
	var t := n.create_tween()
	t.tween_property(m, "shader_parameter/open", 1.0, grow).from(0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "shader_parameter/heat", 0.0, stay * 0.45).from(0.85)
	t.tween_interval(maxf(stay * 0.55 - grow, 0.0))
	t.tween_property(m, "shader_parameter/fade", 0.0, 0.8)


## A flight of great arrows that comes down together after `wait` and stays in the ground.
func volley(at: Vector3, radius: float, count: int, wait: float, stay: float, turn: float) -> void:
	const FALL := 0.24
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = arrow(true)
	mm.instance_count = count
	for i in count:
		var a := i * 2.399 + turn
		var r := radius * sqrt((i + randf()) / count) * 0.96
		var way := Vector3(0.22 + randf_range(-0.12, 0.12), -1.0, randf_range(-0.12, 0.12)).normalized()
		var b := Basis.looking_at(way, Vector3.RIGHT).scaled(Vector3.ONE * randf_range(1.2, 1.7))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * r, 0, sin(a) * r) - way * randf_range(0.45, 0.75)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	var sky := Vector3(-4.6, 21.0, 0)
	_for(n, at + sky, wait + stay + 0.5)
	var t := n.create_tween()
	t.tween_interval(maxf(wait - FALL, 0.0))
	t.tween_property(n, "visible", true, 0.0)
	t.tween_property(n, "global_position", at, FALL)
	t.tween_interval(stay)
	t.tween_property(n, "global_position:y", at.y - 2.2, 0.45).set_ease(Tween.EASE_IN)


## Light drawn in from all sides before something great is let go.
func gather(on: Node3D, c: Color, seconds: float, wide := 3.2) -> void:
	var p := particles("spark", 54, 0.42, 0.16, c, 3.0)
	var m := p.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	m.emission_sphere_radius = wide
	m.radial_accel_min = -wide * 13.0
	m.radial_accel_max = -wide * 9.0
	m.gravity = Vector3.ZERO
	p.position.y = 1.2
	on.add_child(p)
	var t := p.create_tween()
	t.tween_interval(maxf(seconds - 0.2, 0.05))
	t.tween_property(p, "emitting", false, 0.0)
	t.tween_interval(0.5)
	t.tween_callback(p.queue_free)
	# The floor answers: a ring that closes in on the caster.
	var r := mark(wide, c, 2)
	_for(r, Vector3(on.global_position.x, 0.07, on.global_position.z), seconds)
	var u := r.create_tween().set_parallel()
	u.tween_property(mat(r), "shader_parameter/fill", 0.12, seconds).from(1.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	u.tween_property(mat(r), "shader_parameter/fade", 1.0, seconds).from(0.15)


## A small light that leaves one body and flies in an arc to another.
func mote(from: Vector3, to: UnitView, c: Color, seconds := 0.42) -> void:
	var p := particles("spark", 26, 0.32, 0.26, c, 3.0)
	p.local_coords = false
	(p.process_material as ParticleProcessMaterial).gravity = Vector3.ZERO
	_for(p, from, seconds + 0.45)
	var side := Vector3(randf_range(-1, 1), 1.3, randf_range(-1, 1)) * 1.1
	var t := p.create_tween()
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(to):
			p.global_position = from.lerp(to.chest(), k) + side * sin(k * PI), 0.0, 1.0, seconds).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	t.tween_property(p, "emitting", false, 0.0)


## A written seal that drops flat out of the air and stamps the floor.
func stamp(at: Vector3, radius: float, c: Color, wait: float) -> void:
	var n := mark(radius, c, 0)
	mat(n).set_shader_parameter("sign_hue", c.lightened(0.5))
	_for(n, at + Vector3(0, 4.6, 0), wait + 0.4)
	var t := n.create_tween()
	t.tween_property(mat(n), "shader_parameter/fade", 1.0, wait * 0.5).from(0.0)
	t.parallel().tween_property(n, "scale", Vector3.ONE, wait * 0.6).from(Vector3.ONE * 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(n, "rotation:y", TAU * 0.5, wait)
	t.parallel().tween_property(n, "global_position:y", 0.12, 0.16).set_delay(maxf(wait - 0.16, 0.0)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(mat(n), "shader_parameter/fade", 0.0, 0.35)


## The floor gives way: cracks, stones in the air and a skirt of dust.
func shatter(at: Vector3, power: float, c: Color, yaw := 0.0, furrow := false) -> void:
	scar(at, 1.3 + power * 1.5, c, yaw, furrow)
	add_child(Shards.make(at + Vector3(0, 0.15, 0), Stage.rock(), int(6 + power * 10), 3.5 + power * 2.5, 0.20 + power * 0.10, 1.4))
	if power < 1.5:
		dust(at, int(12 + power * 14), 1.4 + power * 0.8, 3.5 + power * 2.5)
	burst(at + Vector3(0, 0.1, 0), Color(1.0, 0.66, 0.32), int(14 + power * 20), 7.0 + power * 4.0, 0.07, 0.45, Vector3.UP, 75.0, 14.0)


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


## Three plates of light that circle a guarded body, open enough to see the fight through.
static func plates(radius: float, tall: float, c: Color) -> MeshInstance3D:
	if not _cache.has("plates"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const STEPS := 6
		for i in 3:
			for j in STEPS:
				for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					var u := (j + q.x) / STEPS
					var a := i * TAU / 3.0 + (u - 0.5) * 1.15
					st.set_uv(Vector2(u, q.y))
					st.add_vertex(Vector3(sin(a), q.y - 0.5, cos(a)))
		_cache["plates"] = st.commit()
	var n := MeshInstance3D.new()
	n.mesh = _cache["plates"]
	n.scale = Vector3(radius, tall, radius)
	n.material_override = shader("guard")
	(n.material_override as ShaderMaterial).set_shader_parameter("tint", c)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## An arrow that points along -Z: shaft, broad head, three feathers.
## A great one is thicker and dull, made to stand in the floor in dozens.
static func arrow(great := false) -> ArrayMesh:
	var id := "great_arrow" if great else "arrow"
	if _cache.has(id):
		return _cache[id]
	var mesh := ArrayMesh.new()
	var lay := Basis(Vector3.RIGHT, -PI / 2)
	for part: Array in [[0.016, 0.016, 0.95, 0.0, Color(0.42, 0.28, 0.16), 0.0], [0.0, 0.055, 0.20, -0.56, Color(0.75, 0.78, 0.80), 0.8]]:
		var c := CylinderMesh.new()
		c.top_radius = part[0] * (1.5 if great else 1.0)
		c.bottom_radius = part[1] * (1.5 if great else 1.0)
		c.height = part[2]
		c.radial_segments = 6
		c.rings = 1
		var st := SurfaceTool.new()
		st.append_from(c, 0, Transform3D(lay, Vector3(0, 0, part[3])))
		var m := StandardMaterial3D.new()
		m.albedo_color = part[4] * (0.75 if great else 1.0)
		if great:
			_thin_by_lens(m)
		m.metallic = part[5]
		m.roughness = 0.5
		st.set_material(m)
		st.commit(mesh)
	var f := SurfaceTool.new()
	f.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var out := Vector3.UP.rotated(Vector3.BACK, i * TAU / 3.0) * 0.09
		for v: Vector3 in [Vector3(0, 0, 0.22), Vector3(0, 0, 0.47), out + Vector3(0, 0, 0.50), Vector3(0, 0, 0.22), out + Vector3(0, 0, 0.50), out + Vector3(0, 0, 0.32)]:
			f.set_normal(out.normalized())
			f.add_vertex(v)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.45, 0.62, 0.22)
	if great:
		fm.albedo_color = Color(0.17, 0.24, 0.11)
		_thin_by_lens(fm)
	fm.emission_enabled = not great
	fm.emission = Color(0.45, 0.70, 0.22)
	fm.emission_energy_multiplier = 0.6
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	f.set_material(fm)
	f.commit(mesh)
	_cache[id] = mesh
	return mesh


## What stands about in dozens thins out by the lens, so it never hides the fight.
static func _thin_by_lens(m: StandardMaterial3D) -> void:
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 3.0
	m.distance_fade_max_distance = 7.5


## The light of a flying letter. One that passes the lens thins out before it can
## white out the screen.
static func ink(c: Color, power: float) -> StandardMaterial3D:
	var m := Stage.glow(c, power).duplicate() as StandardMaterial3D
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 2.8
	m.distance_fade_max_distance = 6.5
	return m


## A flat, broken piece of a letter with a sharp front.
static func glyph() -> ArrayMesh:
	if _cache.has("glyph"):
		return _cache["glyph"]
	var st := SurfaceTool.new()
	for part: Array in [[Vector3(0.10, 0.05, 0.62), Vector3.ZERO, 0.0], [Vector3(0.34, 0.05, 0.09), Vector3(0.0, 0, 0.02), 0.5], [Vector3(0.24, 0.05, 0.08), Vector3(0.08, 0, 0.20), -0.6]]:
		var p := PrismMesh.new() if part[0].z > 0.5 else BoxMesh.new() as PrimitiveMesh
		p.set("size", part[0] if part[0].z <= 0.5 else Vector3(0.16, 0.62, 0.05))
		var b := Basis(Vector3.UP, part[2]) if part[0].z <= 0.5 else Basis(Vector3.RIGHT, -PI / 2)
		st.append_from(p, 0, Transform3D(b, part[1]))
	_cache["glyph"] = st.commit()
	return _cache["glyph"]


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



## One briar: a stem that arches out of the ground and back, set with thorns.
static func _briar() -> ArrayMesh:
	if _cache.has("briar"):
		return _cache["briar"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curve := func(k: float) -> Vector3:
		return Vector3(-cos(k * PI) * 0.75, sin(k * PI * 0.94) - 0.5, sin(k * TAU) * 0.16)
	var part := func(a: Vector3, b: Vector3, wide: float, end: float, sides: int) -> void:
		var c := CylinderMesh.new()
		c.height = a.distance_to(b)
		c.bottom_radius = wide
		c.top_radius = end
		c.radial_segments = sides
		c.rings = 1
		c.cap_bottom = false
		c.cap_top = false
		var y := (b - a).normalized()
		var x := y.cross(Vector3.BACK).normalized()
		st.append_from(c, 0, Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2))
	for i in 12:
		var a: Vector3 = curve.call(i / 12.0)
		var b: Vector3 = curve.call((i + 1) / 12.0)
		var wide := 0.075 * (1.0 - i / 14.0)
		part.call(a, b + (b - a) * 0.1, wide, 0.075 * (1.0 - (i + 1) / 14.0), 6)
		if i > 0:
			var out := (b - a).normalized().cross(Vector3.BACK).rotated((b - a).normalized(), i * 2.4)
			part.call(b, b + out * 0.24 + (b - a).normalized() * 0.07, 0.036, 0.0, 4)
	_cache["briar"] = st.commit()
	return _cache["briar"]


## A thicket that bursts from the ground, stays, and sinks again.
func briars(at: Vector3, radius: float, c: Color, count: int, stay: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _briar()
	mm.instance_count = count
	for i in count:
		var a := i * 2.399
		var r := radius * sqrt((i + 0.5) / count) * 0.82
		var tall := randf_range(0.7, 1.35)
		var wide := randf_range(0.9, 1.5)
		var turn := Basis(Vector3.UP, a + randf_range(0.6, 2.2)) * Basis(Vector3.RIGHT, randf_range(-0.45, 0.45))
		mm.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(wide, tall, wide)), Vector3(cos(a) * r, tall * 0.42, sin(a) * r)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://view/shaders/spike.gdshader")
	m.set_shader_parameter("hue", c)
	n.material_override = m
	_sprout(n, at, stay, 1.4, 0.16)


## Pushes something up out of the floor and pulls it back later.
func _sprout(n: Node3D, at: Vector3, stay: float, tall: float, rise: float) -> void:
	_for(n, at + Vector3(0, -tall, 0), stay + rise + 0.35)
	var t := n.create_tween()
	t.tween_property(n, "position:y", at.y, rise).set_ease(Tween.EASE_OUT)
	t.tween_interval(stay)
	t.tween_property(n, "position:y", at.y - tall, 0.3).set_ease(Tween.EASE_IN)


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
	_sprout(n, at, stay, tall, 0.1)
