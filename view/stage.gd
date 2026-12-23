class_name Stage
extends Node3D
## Builds the arena from Field's numbers and the stone kit. Purely visual.

const TEX := "res://assets/stage/tex/"

static var _kit := {}
static var _mats := {}

var env: Environment
var sun: DirectionalLight3D
var _rng := RandomNumberGenerator.new()
var _batches := {}
var _grass: Array[MultiMeshInstance3D] = []


## Times of day. Sun: tilt, colour, strength. Ambient: colour, strength. Fog
## colour. Sky from the top down, then lit and dark cloud. Exposure.
const HOURS := [
	{"name": "Day", "tilt": -36.0, "sun": Color(1.0, 0.80, 0.56), "power": 2.1, "fill": Color(0.66, 0.68, 0.78), "fill_power": 0.55, "fog": Color(0.76, 0.72, 0.64),
		"zenith": Color(0.23, 0.38, 0.55), "middle": Color(0.60, 0.68, 0.72), "horizon": Color(0.98, 0.80, 0.58), "cloud_lit": Color(1.0, 0.90, 0.78), "cloud_dark": Color(0.50, 0.50, 0.60), "exposure": 1.0, "fire": 1.0},
	{"name": "Dusk", "tilt": -23.0, "sun": Color(1.0, 0.68, 0.46), "power": 2.1, "fill": Color(0.60, 0.58, 0.78), "fill_power": 1.15, "fog": Color(0.70, 0.46, 0.46),
		"zenith": Color(0.13, 0.15, 0.36), "middle": Color(0.52, 0.36, 0.52), "horizon": Color(1.0, 0.55, 0.30), "cloud_lit": Color(1.0, 0.58, 0.44), "cloud_dark": Color(0.30, 0.24, 0.42), "exposure": 1.05, "fire": 1.7},
	{"name": "Night", "tilt": -44.0, "sun": Color(0.86, 0.95, 0.96), "power": 1.0, "fill": Color(0.56, 0.62, 0.70), "fill_power": 1.0, "fog": Color(0.22, 0.27, 0.29),
		"zenith": Color(0.03, 0.065, 0.11), "middle": Color(0.09, 0.15, 0.19), "horizon": Color(0.27, 0.36, 0.38), "cloud_lit": Color(0.40, 0.46, 0.48), "cloud_dark": Color(0.07, 0.095, 0.11), "exposure": 1.06, "fire": 3.0},
]

var _hour := 0
var _fires: Array[OmniLight3D] = []


func _ready() -> void:
	Field.setup()
	_rng.seed = 7
	_light()
	_ground()
	_walls()
	_landmarks()
	_beacons()
	_plants()
	_skyline()
	_crows()
	_flush()
	apply_quality()


# --- Library ----------------------------------------------------------------

static func piece(name: String) -> Mesh:
	if _kit.is_empty():
		for path: String in ["res://assets/stage/kit.glb", "res://assets/stage/nature.glb"]:
			var scene: Node = (load(path) as PackedScene).instantiate()
			for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				for i in m.mesh.get_surface_count():
					m.mesh.surface_set_material(i, _material(String(m.mesh.surface_get_material(i).resource_name).get_slice(".", 0), String(m.name)))
				_kit[String(m.name)] = m.mesh
			scene.free()
	return _kit[name]


static func tex(file: String) -> Texture2D:
	return load(TEX + file)


static func stone(kind: String, tint := Color(0.78, 0.77, 0.77), moss := 1.0) -> ShaderMaterial:
	var id := "%s%s%.1f" % [kind, tint.to_html(), moss]
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://view/shaders/stone.gdshader")
		var base: String = {"brick": "brick", "rubble": "rubble", "trim": "plaster"}[kind]
		m.set_shader_parameter("albedo", tex(base + ".jpg"))
		m.set_shader_parameter("normal_map", tex(base + "_n.jpg"))
		m.set_shader_parameter("brush", tex("brush.jpg"))
		m.set_shader_parameter("tint", tint * (Color(0.92, 0.87, 0.80) if kind == "trim" else Color(1.02, 0.97, 0.92)))
		m.set_shader_parameter("grey", 0.75 if kind == "trim" else 0.6)
		m.set_shader_parameter("moss_amount", moss)
		_mats[id] = m
	return _mats[id]


static func leaf(cut: String, low: Color, high: Color, tall: float, sway := 0.12, textured := 0.0) -> ShaderMaterial:
	var id := cut + low.to_html() + str(tall)
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://view/shaders/leaf.gdshader")
		m.set_shader_parameter("cut", tex(cut))
		m.set_shader_parameter("low", low)
		m.set_shader_parameter("high", high)
		m.set_shader_parameter("tall", tall)
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("use_texture", textured)
		_mats[id] = m
	return _mats[id]


static func _plain(file: String, tint := Color.WHITE, metal := 0.0, rough := 0.9) -> ShaderMaterial:
	var id := file + tint.to_html()
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://view/shaders/plain.gdshader")
		m.set_shader_parameter("albedo", tex(file))
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("rough", rough)
		_mats[id] = m
	return _mats[id]


## Bare broken stone, for pieces too small and too new to carry moss.
static func rock() -> ShaderMaterial:
	return _plain("rubble.jpg", Color(0.78, 0.76, 0.72))


## Old gold: the wear shows in the shine, not as blots in the colour.
static func _gilt() -> StandardMaterial3D:
	if not _mats.has("gilt"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.83, 0.55, 0.20)
		m.metallic = 0.75
		m.roughness = 0.62
		m.roughness_texture = tex("brush.jpg")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.35
		m.rim_enabled = true
		m.rim = 0.4
		_mats["gilt"] = m
	return _mats["gilt"]


static func glow(c: Color, power := 2.5) -> StandardMaterial3D:
	var id := "glow" + c.to_html() + str(power)
	if not _mats.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = power
		m.rim_enabled = true
		_mats[id] = m
	return _mats[id]


## The living stone in towers and Oathstones.
static func gem(c: Color, power := 1.6) -> ShaderMaterial:
	var id := "gem" + c.to_html() + str(power)
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://view/shaders/gem.gdshader")
		m.set_shader_parameter("hue", c)
		m.set_shader_parameter("power", power)
		_mats[id] = m
	return _mats[id]


static func _material(name: String, owner_name: String) -> Material:
	match name:
		"brick", "rubble", "trim":
			if owner_name.begins_with("ridge"):
				return stone("rubble", Color(0.42, 0.44, 0.50), 0.7)
			return stone(name)
		"gold":
			return _gilt()
		"glow":
			return glow(Color(0.75, 0.62, 1.0))
		"water":
			return glow(Color(0.35, 0.85, 0.8), 0.9)
		"cloth":
			return _plain("clothtrim.jpg", Color(0.7, 0.3, 0.2))
		"Bark_NormalTree":
			return _plain("bark.jpg", Color(0.75, 0.68, 0.64))
		"Bark_TwistedTree", "Bark_DeadTree":
			return _plain("bark_twisted.jpg", Color(0.72, 0.62, 0.55))
		"Leaves_NormalTree":
			var seasons := {"CommonTree_1": [Color(0.38, 0.27, 0.05), Color(0.84, 0.66, 0.20)], "CommonTree_3": [Color(0.30, 0.30, 0.06), Color(0.72, 0.66, 0.24)], "CommonTree_5": [Color(0.26, 0.15, 0.13), Color(0.58, 0.40, 0.30)]}
			return leaf("leaf_common.png", seasons[owner_name][0], seasons[owner_name][1], 8.0)
		"Leaves_TwistedTree":
			if owner_name == "Bush_Common":
				return leaf("leaf_twisted.png", Color(0.16, 0.20, 0.06), Color(0.55, 0.48, 0.14), 1.6, 0.05)
			return leaf("leaf_twisted.png", Color(0.34, 0.20, 0.06), Color(0.80, 0.58, 0.20), 16.0, 0.2)
		"Leaves_Pine":
			return leaf("leaf_pine.png", Color(0.05, 0.10, 0.08), Color(0.17, 0.27, 0.15), 7.5, 0.08)
		"Leaves":
			return leaf("leaves.png", Color(0.3, 0.3, 0.1), Color(0.5, 0.45, 0.15), 1.0, 0.05, 0.75)
		"Flowers":
			return leaf("flowers.png", Color.WHITE, Color.WHITE, 2.0, 0.06, 1.0)
		"Grass":
			if not _mats.has("grass"):
				var g := ShaderMaterial.new()
				g.shader = load("res://view/shaders/grass.gdshader")
				g.set_shader_parameter("brush", tex("brush.jpg"))
				_mats["grass"] = g
			return _mats["grass"]
		"Rocks", "PathRocks":
			return _plain("rocks.jpg", Color(0.82, 0.78, 0.78))
		"Mushrooms":
			return _plain("mushrooms.jpg")
		"MI_Vine":
			var ivy := leaf("leaf_vine.png", Color(0.25, 0.27, 0.10), Color(0.46, 0.42, 0.14), 3.0, 0.03)
			ivy.set_shader_parameter("ball", 0.0)
			return ivy
		"MI_Trim_Metal":
			return _plain("metal.jpg", Color(0.8, 0.75, 0.7), 0.5, 0.6)
		"MI_Banner":
			return _plain("clothtrim.jpg", Color(0.7, 0.62, 0.5))
		"MI_WoodTrim_Wear":
			return _plain("woodtrim.jpg", Color(0.75, 0.68, 0.62))
	return _plain("furniture.jpg", Color(0.85, 0.78, 0.7))


## Queues a piece; _flush draws all of one kind in one patch of ground together.
## Patches keep what is behind the camera, or far away, cheap.
func put(name: String, at: Vector3, turn := 0.0, size := Vector3.ONE, distant := false) -> void:
	var grass := name.begins_with("Grass")
	var patch := 18.0 if grass else 90.0
	# Two blades in three are only drawn close by; far off the ground carries it.
	var kept := "far" if distant else ("near" if grass and _rng.randf() < 0.66 else "")
	var key := "%s|%d|%d|%s" % [name, floori(at.x / patch), roundi(at.z / patch), kept]
	if not _batches.has(key):
		_batches[key] = []
	_batches[key].append(Transform3D(Basis(Vector3.UP, turn).scaled_local(size), at))


func _flush() -> void:
	for key: String in _batches:
		var list: Array = _batches[key]
		var name := key.get_slice("|", 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = piece(name)
		# Walls and columns know their size, so one in the way can go as a whole.
		var whole := name.begins_with("wall") or name.begins_with("column") or name.begins_with("arch") or name == "plinth"
		var gate: float = {"arch_side": 3.0, "arch_grand": 7.4}.get(name, 0.0)
		mm.use_custom_data = whole
		mm.use_colors = whole
		mm.instance_count = list.size()
		var box := mm.mesh.get_aabb()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			if whole:
				mm.set_instance_custom_data(i, Color(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z), box.end.y, 1.0 + gate))
				mm.set_instance_color(i, Color.WHITE)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		var small := name.begins_with("Grass") or name.begins_with("Pebble") or name.begins_with("Flower") or name.begins_with("Plant") or name.begins_with("Mush") or name.begins_with("Fern")
		if small:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("share", 0.55 if key.ends_with("near") else 1.0)
			_grass.append(node)
		if name.begins_with("ridge") or key.ends_with("far"):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_batches.clear()


# --- Light ------------------------------------------------------------------

func _light() -> void:
	var noise := NoiseTexture2D.new()
	noise.width = 512
	noise.height = 512
	noise.seamless = true
	var fbm := FastNoiseLite.new()
	fbm.frequency = 0.008
	fbm.fractal_octaves = 5
	noise.noise = fbm
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://view/shaders/sky.gdshader")
	sky_mat.set_shader_parameter("noise", noise)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.68, 0.78)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.12
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.14
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 38.0
	env.fog_depth_end = 260.0
	env.fog_depth_curve = 0.9
	env.fog_density = 0.72
	env.fog_light_color = Color(0.76, 0.72, 0.64)
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	# Low and from the side: both teams fight across the light, never into it.
	sun.rotation_degrees = Vector3(-36, 68, 0)
	sun.light_color = Color(1.0, 0.80, 0.56)
	sun.light_energy = 2.1
	sun.shadow_enabled = true
	sun.directional_shadow_blend_splits = true
	add_child(sun)


## Crows over the broken halls, so the sky is never still.
func _crows() -> void:
	# Body and two wings, as five flat triangles pointing down +z.
	var pts: Array[Vector3] = [
		Vector3(0, 0, 0.42), Vector3(0.09, 0, 0.05), Vector3(-0.09, 0, 0.05),
		Vector3(0.09, 0, 0.05), Vector3(0, 0, -0.45), Vector3(-0.09, 0, 0.05),
		Vector3(0.05, 0, 0.2), Vector3(0.85, 0, -0.12), Vector3(0.05, 0, -0.14),
		Vector3(-0.05, 0, 0.2), Vector3(-0.05, 0, -0.14), Vector3(-0.85, 0, -0.12),
		Vector3(0, 0, -0.3), Vector3(0.12, 0, -0.52), Vector3(-0.12, 0, -0.52)]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array(pts)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := ShaderMaterial.new()
	m.shader = load("res://view/shaders/crow.gdshader")
	mesh.surface_set_material(0, m)
	for at: Vector3 in [Vector3(-34, 15, -34), Vector3(36, 17, 30), Vector3(4, 21, -92), Vector3(-6, 20, 92)]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 11
		for i in 11:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.position = at
		n.custom_aabb = AABB(Vector3(-24, -4, -24), Vector3(48, 18, 48))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)


## Turns the sky, sun, fog and fires to another time of day.
func set_hour(i: int) -> void:
	_hour = i
	var h: Dictionary = HOURS[i]
	sun.rotation_degrees.x = h.tilt
	sun.light_color = h.sun
	sun.light_energy = h.power
	env.ambient_light_color = h.fill
	env.ambient_light_energy = h.fill_power
	env.fog_light_color = h.fog
	RenderingServer.global_shader_parameter_set("night", [0.0, 0.15, 1.0][i])
	var sky := env.sky.sky_material as ShaderMaterial
	for k: String in ["zenith", "middle", "horizon", "cloud_lit", "cloud_dark"]:
		sky.set_shader_parameter(k, h[k])
	sky.set_shader_parameter("stars", 1.0 if h.name == "Night" else 0.0)
	for l in _fires:
		l.light_energy = l.get_meta("power") * float(h.fire)
	apply_quality()


func apply_quality() -> void:
	var q := Settings.graphics
	env.ssao_enabled = q >= 1
	# The full renderer adds contact shadow, so it needs a little more light.
	var full := RenderingServer.get_current_rendering_method() == "forward_plus"
	env.tonemap_exposure = (1.28 if full else 1.12) * float(HOURS[_hour].exposure)
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssil_enabled = q >= 3
	env.volumetric_fog_enabled = q >= 2
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(1.0, 0.9, 0.78)
	env.volumetric_fog_length = 80.0
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_sky_affect = 0.0
	env.sdfgi_enabled = q >= 3
	sun.directional_shadow_max_distance = [40.0, 60.0, 85.0, 110.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.3
	for g in _grass:
		g.visibility_range_end = [26.0, 42.0, 60.0, 90.0][q] * float(g.get_meta("share"))
		g.visibility_range_end_margin = 4.0
		g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][q]
	vp.scaling_3d_scale = [0.77, 1.0, 1.0, 1.0][q]


func _flame(at: Vector3, size := 1.0, light := true) -> void:
	var p := Fx.flame(size)
	p.position = at
	add_child(p)
	if light:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.22)
		l.light_energy = 2.2 * size
		l.omni_range = 9.0 * size
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45.0
		l.distance_fade_length = 10.0
		l.set_meta("power", l.light_energy)
		_fires.append(l)
		l.position = at + Vector3(0, 0.5, 0)
		add_child(l)


# --- Ground -----------------------------------------------------------------

static func rise(x: float, z: float) -> float:
	var out := -Field.exact(Vector2(x, z))
	if out < 0.7:
		return -0.02 if out > 0.0 else 0.0
	var bank := smoothstep(0.7, 1.5, out) * 2.3
	var hill := smoothstep(3.0, 40.0, out) * 15.0
	return bank + hill + sin(x * 0.21) * cos(z * 0.17) * smoothstep(2.0, 10.0, out) * 1.2


func _ground() -> void:
	var img := Image.create(368, 672, false, Image.FORMAT_RGB8)
	for y in 672:
		for x in 368:
			var p := Vector2(x / 4.0 - 46.0 + 0.125, y / 4.0 - 84.0 + 0.125)
			var d := Field.clearance(p)
			var lane := smoothstep(9.6, 6.6, absf(p.x)) if absf(p.y) < 57.0 else 1.0
			var gate := smoothstep(3.6, 2.0, minf(absf(absf(p.y) - 11.0), absf(absf(p.y) - 39.0))) * smoothstep(17.0, 13.0, absf(p.x)) * 0.8
			var ring := smoothstep(12.5, 10.0, p.distance_to(Field.COURT))
			var pool := smoothstep(6.5, 4.5, p.distance_to(Field.FONT)) * 0.9
			var base := smoothstep(56.0, 59.0, absf(p.y))
			img.set_pixel(x, y, Color(maxf(maxf(lane, gate), maxf(maxf(ring, pool), base)), smoothstep(2.0, 0.0, d), maxf(ring, maxf(base, pool))))
	img.generate_mipmaps()
	var m := ShaderMaterial.new()
	m.shader = load("res://view/shaders/ground.gdshader")
	for pair: Array in [["stone", "rubble.jpg"], ["stone_n", "rubble_n.jpg"], ["slab", "brick.jpg"], ["slab_n", "brick_n.jpg"], ["earth", "plaster.jpg"], ["brush", "brush.jpg"]]:
		m.set_shader_parameter(pair[0], tex(pair[1]))
	m.set_shader_parameter("mask", ImageTexture.create_from_image(img))
	# One metre near the arena, coarse beyond it.
	var xs := _steps(130.0, 46.0)
	var zs := _steps(170.0, 84.0)
	var pts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	for z in zs:
		for x in xs:
			pts.append(Vector3(x, rise(x, z), z))
	var w := xs.size()
	for i in pts.size():
		var a := pts[i - 1] if i % w > 0 else pts[i]
		var b := pts[i + 1] if i % w < w - 1 else pts[i]
		var c := pts[i - w] if i >= w else pts[i]
		var d := pts[i + w] if i + w < pts.size() else pts[i]
		norms.append((d - c).cross(b - a).normalized())
		tans.append_array([1.0, 0.0, 0.0, 1.0])
	var idx := PackedInt32Array()
	for j in zs.size() - 1:
		for i in w - 1:
			var k := j * w + i
			idx.append_array([k, k + 1, k + w, k + 1, k + w + 1, k + w])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = tans
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, m)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	add_child(node)
	# Level earth under the banks, seen where a bank thins out for the camera.
	var under := PlaneMesh.new()
	under.size = Vector2(130, 210)
	under.material = m
	var bed := MeshInstance3D.new()
	bed.mesh = under
	bed.position.y = -0.06
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)


func _steps(far: float, near: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var x := -far
	while x < far + 0.01:
		out.append(x)
		x += 1.0 if absf(x + 0.5) < near else 6.0
	return out


# --- Walls ------------------------------------------------------------------

func _walls() -> void:
	var rects: Array[Vector4] = []
	for f in Field.FLOORS:
		rects.append(f)
		if f.y != 0.0:
			rects.append(Vector4(f.x, -f.y, f.z, f.w))
	for r in rects:
		_edge(Vector2(r.x - r.z, r.y - r.w), Vector2(r.x + r.z, r.y - r.w), Vector2(0, 1))
		_edge(Vector2(r.x - r.z, r.y + r.w), Vector2(r.x + r.z, r.y + r.w), Vector2(0, -1))
		_edge(Vector2(r.x - r.z, r.y - r.w), Vector2(r.x - r.z, r.y + r.w), Vector2(1, 0))
		_edge(Vector2(r.x + r.z, r.y - r.w), Vector2(r.x + r.z, r.y + r.w), Vector2(-1, 0))


## Lays wall pieces along the parts of a floor edge that really end in a wall.
func _edge(a: Vector2, b: Vector2, inward: Vector2) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var n := int(length * 4.0)
	var from := -1.0
	for i in n + 1:
		var t := (i + 0.5) / 4.0
		var p := a + dir * t
		var closed := i < n and Field._box_open(p - inward * 0.1) <= 0.0 and Field._box_open(p + inward * 0.1) > 0.0
		if closed and from < 0.0:
			from = i / 4.0
		elif not closed and from >= 0.0:
			_run(a + dir * from, a + dir * (i / 4.0), inward)
			from = -1.0


func _run(a: Vector2, b: Vector2, inward: Vector2) -> void:
	var length := a.distance_to(b)
	if length < 0.6:
		return
	var mid := (a + b) * 0.5
	var low := absf(mid.x) > 8.5 and absf(mid.x) < 14.5 and absf(mid.y) < 56.0
	var count := maxi(1, roundi(length / 4.0))
	var turn := atan2(inward.x, inward.y)
	for i in count:
		var p := a.lerp(b, (i + 0.5) / count)
		var roll := _rng.randf()
		var kind := ("a" if roll < 0.4 else ("b" if roll < 0.8 else "c"))
		put(("wall_low_" if low else "wall_high_") + kind, Vector3(p.x, 0, p.y), turn, Vector3(length / count / 4.0, _rng.randf_range(0.94, 1.06), 1.0))
		if _rng.randf() < 0.32:
			var v := p + inward * 0.04
			put(["Prop_Vine1", "Prop_Vine4", "Prop_Vine6"][_rng.randi() % 3], Vector3(v.x, _rng.randf_range(1.6, 3.0) if not low else _rng.randf_range(0.6, 1.2), v.y), turn, Vector3.ONE * _rng.randf_range(1.0, 1.7))
		if _rng.randf() < 0.16:
			var r := p + inward * 0.35
			put("rubble_a" if _rng.randf() < 0.5 else "rubble_b", Vector3(r.x, -0.05, r.y), _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(0.35, 0.6))
	for c: Vector2 in [a, b]:
		var h := 1.7 if low else 2.5
		put("plinth", Vector3(c.x, 0, c.y) - Vector3(inward.x, 0, inward.y) * 0.5, 0.0, Vector3(0.62, h, 0.62))


func _landmarks() -> void:
	for s: float in [1.0, -1.0]:
		for x: float in [-11.25, 11.25]:
			for z: float in [11.0, 39.0]:
				put("arch_side", Vector3(x, 0, z * s), PI / 2, Vector3(1, 1, 1.15))
				_flame(Vector3(x - signf(x) * 2.6, 3.0, z * s + 3.6), 0.55, z < 20.0)
				put("Torch_Metal", Vector3(x - signf(x) * 2.5, 2.3, z * s + 3.6), -signf(x) * PI / 2, Vector3.ONE * 1.3)
		put("arch_grand", Vector3(0, 0, 57.0 * s), 0.0, Vector3(1.25, 1.0, 1.0))
		for c in Field.COLUMNS:
			if c.y > 50.0:
				continue
			var broken := c.x < 0.0 or absf(c.y) < 7.0
			put("column_broken" if broken else "column", Vector3(c.x, 0, c.y * s), 0.0, Vector3(c.z / 0.8, 1.0, c.z / 0.8))
		for r in Field.RUINS:
			put("ruin", Vector3(r.x, 0, r.y * s), 0.0 if s > 0 else PI)
		var team := 0 if s > 0 else 1
		for x: float in [-8.0, 8.0]:
			banner(Vector3(x * 1.14, 9.6, (57.0 - 1.5) * s), 0.0 if s < 0 else PI, team, Vector2(1.7, 5.0))
			banner(Vector3(x * 1.8, 5.0, 79.7 * s), PI if s > 0 else 0.0, team, Vector2(1.6, 3.8))
			banner(Vector3(signf(x) * 8.8, 3.4, 24.0 * s), -signf(x) * PI / 2, team, Vector2(1.3, 2.7))
			banner(Vector3(signf(x) * 8.8, 3.4, 47.0 * s), -signf(x) * PI / 2, team, Vector2(1.3, 2.7))
			_flame(Vector3(x * 1.6, 1.75, 70.0 * s), 1.0)
			put("plinth", Vector3(x * 1.6, 0, 70.0 * s), 0.0, Vector3(0.5, 0.75, 0.5))
			_statue("oathwarden" if x < 0 else "thornwright", Vector3(signf(x) * 11.25, 0, 25.0 * s), -signf(x) * PI / 2)
	put("font", Vector3(Field.FONT.x, 0, Field.FONT.y))
	for p: Array in [["Barrel", -23.6, 40.6, 0.0], ["Barrel", -22.8, 41.2, 1.0], ["Crate_Wooden", -24.9, 41.0, 0.4], ["Prop_Wagon", 23.2, 38.0, 0.7], ["WeaponStand", -13.5, 74.0, 1.2], ["Stall_Empty", 14.6, 65.0, -1.57], ["Barrel", 15.2, 67.4, 0.0], ["Crate_Wooden", 15.0, 62.4, 0.2]]:
		for s: float in [1.0, -1.0]:
			put(p[0], Vector3(p[1], 0, p[2] * s), p[3] if s > 0 else PI - p[3], Vector3.ONE * 1.25)


## One thing on each side that can be seen from anywhere on that side: water that
## falls behind the Font, and dead giants that stand over the Colossus's flank.
func _beacons() -> void:
	put("bridge", Vector3(-43.5, -1.5, 0), PI / 2, Vector3(1.0, 1.25, 1.2))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ACROSS := 6
	const DOWN := 14
	for i in ACROSS + 1:
		for j in DOWN + 1:
			var v := float(j) / DOWN
			var x := float(i) / ACROSS
			st.set_uv(Vector2(x, v))
			st.set_normal(Vector3(1, 0.2, 0).normalized())
			st.add_vertex(Vector3(4.2 * sqrt(v) + 0.5 * sin(x * PI), 17.4 * (1.0 - v * v), (x - 0.5) * lerpf(6.0, 7.6, v)))
	for i in ACROSS:
		for j in DOWN:
			var k := i * (DOWN + 1) + j
			for q: int in [k, k + 1, k + DOWN + 1, k + 1, k + DOWN + 2, k + DOWN + 1]:
				st.add_index(q)
	var m := ShaderMaterial.new()
	m.shader = load("res://view/shaders/fall.gdshader")
	m.set_shader_parameter("brush", tex("brush.jpg"))
	var fall := MeshInstance3D.new()
	fall.mesh = st.commit()
	fall.material_override = m
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.position = Vector3(-41.6, 0.4, 0)
	add_child(fall)
	var mist := Fx.particles("dust", 14, 2.6, 5.0, Color(0.75, 0.92, 0.92, 0.20), 1.0)
	var pm := mist.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1.0, 0.3, 3.4)
	pm.gravity = Vector3(0.4, 0.3, 0)
	mist.position = Vector3(-37.0, 1.4, 0)
	add_child(mist)
	for s: float in [1.0, -1.0]:
		var at := Vector3(38.0, -2.5, 33.0 * s)
		var giant := _carved("colossus", at, PI / 2 - 0.45 * s, 6.6)
		giant.shade(false)
		if s < 0:
			# This one is sinking.
			giant.position.y = -4.5
			giant.rotation.z = 0.32


func banner(at: Vector3, turn: float, team: int, size: Vector2) -> void:
	var n := cloth(team, size)
	n.position = at
	n.rotation.y = turn
	add_child(n)


## A hanging banner, its top edge at the node's origin.
static func cloth(team: int, size: Vector2) -> MeshInstance3D:
	var id := "banner%d" % team
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://view/shaders/banner.gdshader")
		m.set_shader_parameter("dye", Figure.TEAM[team])
		m.set_shader_parameter("brush", tex("brush.jpg"))
		_mats[id] = m
	var q := PlaneMesh.new()
	q.orientation = PlaneMesh.FACE_Z
	q.size = size
	q.subdivide_depth = 10
	q.subdivide_width = 4
	q.center_offset = Vector3(0, -size.y * 0.5, 0)
	q.material = _mats[id]
	var n := MeshInstance3D.new()
	n.mesh = q
	return n


func _statue(who: String, at: Vector3, turn: float) -> void:
	put("plinth", at, 0.0, Vector3(1.0, 1.35, 1.0))
	_carved(who, at + Vector3(0, 3.05, 0), turn, 1.55)


## A figure cut from the same pale stone as the walls, held in one pose.
func _carved(who: String, at: Vector3, turn: float, size: float) -> Figure:
	var f := Figure.make(who, 0, false)
	f.position = at
	f.rotation.y = turn
	f.scale = Vector3.ONE * size
	add_child(f)
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = tex("plaster.jpg")
	rock.albedo_color = Color(0.62, 0.62, 0.64)
	rock.vertex_color_use_as_albedo = true
	rock.uv1_triplanar = true
	rock.uv1_scale = Vector3.ONE * 0.6
	rock.roughness = 0.95
	for m in f.meshes:
		for i in m.mesh.get_surface_count():
			# A dead giant keeps its own weathered stone; only its lights are out.
			var own := m.mesh.surface_get_material(i).resource_name
			if who == "colossus" and (own.begins_with("stone") or own.begins_with("moss")):
				var cold := m.get_surface_override_material(i).duplicate()
				if cold is ShaderMaterial:
					cold.set_shader_parameter("wound", 0.0)
				m.set_surface_override_material(i, cold)
				continue
			m.set_surface_override_material(i, rock)
	f.freeze_soon()
	return f


# --- Plants -----------------------------------------------------------------

func _plants() -> void:
	var trees: Array[String] = ["CommonTree_1", "CommonTree_3", "CommonTree_5", "CommonTree_1", "CommonTree_3", "Pine_1"]
	# Along the banks between lane and flanks, then the woods outside.
	var tries := 0
	var planted: Array[Vector2] = []
	while planted.size() < 210 and tries < 5000:
		tries += 1
		var p := Vector2(_rng.randf_range(-95, 95), _rng.randf_range(-125, 125))
		var out := -Field.exact(p)
		var inner := absf(p.x) < 13.5 and absf(p.y) < 52.0
		if out < (1.7 if inner else 4.0) or (inner and _rng.randf() < 0.45) or (not inner and _rng.randf() < smoothstep(30.0, 70.0, out)):
			continue
		var close := false
		for o in planted:
			if o.distance_to(p) < (6.5 if inner else 3.6):
				close = true
				break
		if close or (absf(p.x) > 9.0 and absf(p.x) < 13.5 and absf(absf(p.y) - 25.0) < 3.5):
			continue
		# Nothing grows before the falls or the giants.
		if (p.x < -34.0 and absf(p.y) < 9.0) or (p.x > 26.0 and p.x < 50.0 and absf(absf(p.y) - 31.0) < 11.0):
			continue
		planted.append(p)
		var kind: String = trees[_rng.randi() % trees.size()]
		if out > 14.0 and _rng.randf() < 0.5:
			kind = "Pine_1" if _rng.randf() < 0.5 else "Pine_3"
		var s := _rng.randf_range(0.62, 0.8) if inner else _rng.randf_range(1.0, 1.7)
		put(kind, Vector3(p.x, rise(p.x, p.y) - 0.15, p.y), _rng.randf() * TAU, Vector3(s, s * _rng.randf_range(0.9, 1.15), s), out > 14.0)
	for t: Array in [["TwistedTree_1", 47.5, 0.5, 1.25], ["TwistedTree_4", -42.0, 17.0, 1.0], ["TwistedTree_1", 26.0, 90.0, 1.1], ["TwistedTree_4", -26.0, 91.0, 1.1], ["TwistedTree_4", 27.0, -91.0, 1.1], ["TwistedTree_1", -26.0, -90.0, 1.1]]:
		put(t[0], Vector3(t[1], rise(t[1], t[2]) - 0.5, t[2]), t[1], Vector3.ONE * float(t[3]))
	for i in 420:
		var p := Vector2(_rng.randf_range(-44, 44), _rng.randf_range(-82, 82))
		var d := Field.exact(p)
		if d < -1.4 and d > -6.0:
			put("Bush_Common", Vector3(p.x, rise(p.x, p.y) - 0.1, p.y), _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(0.7, 1.25), true)
		elif d > 0.1 and d < 1.0 and _rng.randf() < 0.45 and absf(p.y) < 56.0:
			put(["Fern_1", "Plant_1", "Bush_Common", "Fern_1", "Mushroom_Common"][_rng.randi() % 5], Vector3(p.x, 0, p.y), _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(0.3, 0.55))
	for i in 17000:
		var p := Vector2(_rng.randf_range(-45, 45), _rng.randf_range(-80, 80))
		var d := Field.clearance(p)
		var paved := absf(p.x) < 9.2 or absf(p.y) > 56.0 or p.distance_to(Field.COURT) < 11.0 or p.distance_to(Field.FONT) < 5.5
		if paved and (d < 0.0 or d > 0.7):
			continue
		if d < -5.0 or (d < 0.0 and d > -1.2):
			continue
		if d > 0.7 and _rng.randf() < 0.25:
			continue
		var s := _rng.randf_range(0.22, 0.42) * (1.5 if d < 0.0 else 1.0)
		put("Grass_Common_Short" if _rng.randf() < 0.75 else "Grass_Wispy_Tall", Vector3(p.x, rise(p.x, p.y), p.y), _rng.randf() * TAU, Vector3(s, s * _rng.randf_range(0.7, 1.2), s))
	for i in 60:
		var p := Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-100, 100))
		var d := -Field.exact(p)
		if d > 3.0:
			put(["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"][_rng.randi() % 3], Vector3(p.x, rise(p.x, p.y) - 0.4, p.y), _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(0.8, 2.6))


func _skyline() -> void:
	for s: float in [1.0, -1.0]:
		put("facade", Vector3(0, 1.0, 88.0 * s), 0.0 if s < 0 else PI, Vector3(1.25, 1.15, 1.2))
		put("spire", Vector3(-17, 2.0, 92.0 * s), 0.0, Vector3(1.0, 1.1, 1.0))
		put("spire", Vector3(18, 2.0, 96.0 * s), 0.3, Vector3(0.9, 0.8, 0.9))
		put("nave", Vector3(49.0, 2.5, 21.0 * s), -PI / 2)
		put("nave", Vector3(-38.0, 2.0, 27.0 * s), PI / 2, Vector3(1, 0.9, 1))
		put("spire", Vector3(56, 6.0, 44.0 * s), 0.5, Vector3(1.2, 1.35, 1.2))
		put("spire", Vector3(-50, 6.0, 52.0 * s), 0.2, Vector3(1.1, 1.1, 1.1))
		put("ridge_a", Vector3(0, 2, 150.0 * s), 0.0 if s < 0 else PI, Vector3(1.5, 1.2, 1))
	put("facade", Vector3(50.5, 2.5, 0), -PI / 2, Vector3(1.2, 1.15, 1.2))
	put("bridge", Vector3(-68, 4.0, 0), PI / 2, Vector3(1.6, 1.3, 1.3))
	put("ridge_b", Vector3(118, 4, 0), -PI / 2, Vector3(1.4, 1.5, 1))
	put("ridge_b", Vector3(-118, 4, 0), PI / 2, Vector3(1.4, 1.5, 1))
