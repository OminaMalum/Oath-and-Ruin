class_name Chain
extends Node3D
## Real iron links strung between two moving points. The ends are read every
## frame, so the chain follows a hand, a flying hook or a body being hauled.

const PITCH := 0.27  ## Distance from one link to the next.
const MOST := 160

var from: Callable  ## -> Vector3
var to: Callable  ## -> Vector3
var curl := Vector3.ZERO  ## How far the middle trails behind a swing.
var sag := 0.0  ## How far the middle hangs.
var left := INF  ## Seconds before it lets go.
var until: Callable  ## Lets go when this turns true.
var age := 0.0

var _links: MultiMesh
var _hook: Node3D
var _going := 0.0
var _a := Vector3.ZERO
var _b := Vector3.ZERO
static var _link: ArrayMesh
static var _iron: StandardMaterial3D


static func make(start: Callable, end: Callable, hue: Color, hooked := false) -> Chain:
	var c := Chain.new()
	c.from = start
	c.to = end
	c._links = MultiMesh.new()
	c._links.transform_format = MultiMesh.TRANSFORM_3D
	c._links.mesh = _torus()
	c._links.instance_count = MOST
	c._links.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = c._links
	n.material_override = _metal(hue)
	n.custom_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 30, 60))
	c.add_child(n)
	if hooked:
		c._hook = _make_hook(hue)
		c.add_child(c._hook)
	return c


static func _metal(hue: Color) -> StandardMaterial3D:
	if _iron == null:
		_iron = StandardMaterial3D.new()
		_iron.albedo_color = Color(0.17, 0.165, 0.18)
		_iron.metallic = 0.85
		_iron.roughness = 0.42
		_iron.emission_enabled = true
		_iron.emission = hue
		_iron.emission_energy_multiplier = 0.10
	return _iron


## One long link, lying along Z.
static func _torus() -> ArrayMesh:
	if _link:
		return _link
	var t := TorusMesh.new()
	t.inner_radius = 0.055
	t.outer_radius = 0.135
	t.rings = 10
	t.ring_segments = 5
	var st := SurfaceTool.new()
	st.append_from(t, 0, Transform3D(Basis.from_scale(Vector3(0.85, 1.0, 1.65)), Vector3.ZERO))
	_link = st.commit()
	return _link


static func _make_hook(hue: Color) -> Node3D:
	var n := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A claw of three curved tines that open forward (toward -Z).
	for tine in 3:
		var turn := Basis(Vector3.BACK, tine * TAU / 3.0)
		var last := Vector3(0, 0, 0.12)
		for i in 5:
			var k := (i + 1) / 5.0
			var next := Vector3(0, sin(k * 2.5) * 0.24, 0.12 - k * 0.52)
			var seg := CylinderMesh.new()
			seg.height = last.distance_to(next) * 1.12
			seg.bottom_radius = 0.062 * (1.05 - k * 0.8)
			seg.top_radius = 0.062 * (1.05 - (k - 0.2) * 0.8)
			seg.radial_segments = 6
			seg.rings = 1
			var y := (last - next).normalized()
			var x := Vector3.RIGHT
			st.append_from(seg, 0, Transform3D(turn, Vector3.ZERO) * Transform3D(Basis(x, y, x.cross(y)), (last + next) / 2))
			last = next
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _metal(hue)
	n.add_child(m)
	n.add_child(Fx.streak(1.1, 0.10, Color(hue, 0.5)))
	var l := OmniLight3D.new()
	l.light_color = hue
	l.light_energy = 1.3
	l.omni_range = 4.0
	n.add_child(l)
	return n


## Ends the chain on its own: it falls slack and fades from the far end.
func let_go() -> void:
	if _going <= 0.0:
		_going = 0.001


func _process(delta: float) -> void:
	age += delta
	left -= delta
	if left <= 0.0 or (until.is_valid() and until.call()):
		let_go()
	if _going > 0.0:
		_going += delta / 0.16
		if _going >= 1.0:
			queue_free()
			return
	# A body can leave the field while the chain is still on it.
	if from.is_valid():
		_a = from.call()
	if to.is_valid():
		_b = to.call()
	var a := _a
	var b := _b
	# Letting go, the far end runs home to the hand.
	b = b.lerp(a, ease(clampf(_going, 0.0, 1.0), 1.6))
	string(a, b)


func string(a: Vector3, b: Vector3) -> void:
	var way := b - a
	var n := clampi(roundi(way.length() / PITCH), 1, MOST)
	_links.visible_instance_count = n
	var before := a
	for i in n:
		var k := (i + 1.0) / n
		var p := a + way * k + (curl - Vector3(0, sag, 0)) * 4.0 * k * (1.0 - k)
		var z := p - before
		if z.length_squared() < 0.00001:
			z = Vector3.FORWARD
		var up := Vector3.RIGHT if absf(z.normalized().y) > 0.98 else Vector3.UP
		var face := Basis.looking_at(z, up)
		if i % 2 == 1:
			face = face * Basis(Vector3.BACK, PI / 2)
		_links.set_instance_transform(i, Transform3D(face, (p + before) / 2))
		before = p
	if _hook and way.length_squared() > 0.01:
		var up := Vector3.RIGHT if absf(way.normalized().y) > 0.98 else Vector3.UP
		_hook.transform = Transform3D(Basis.looking_at(way, up), b)
