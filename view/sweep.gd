class_name Sweep
extends MeshInstance3D
## The ribbon a weapon cuts through the air, drawn from where it really was.

const LIFE := 0.16
const FINE := 8  ## Pieces between two frames, so a fast swing stays round.

var ends := Callable()  ## Gives the weapon's inner and outer end and the body's middle, in the world.
var left := 0.3
var wait := 0.0  ## The wind up leaves no light, only the cut does.
var _path: Array[Array] = []  ## inner, outer, age, middle of the body
var _sheet := ImmediateMesh.new()


static func make(points: Callable, hue: Color, windup: float) -> Sweep:
	var s := Sweep.new()
	s.ends = points
	s.wait = maxf(windup - 0.13, 0.0)
	s.left = windup + 0.10
	s.mesh = s._sheet
	s.top_level = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.custom_aabb = AABB(Vector3(-60, -2, -100), Vector3(120, 14, 200))
	var m := Fx.shader("sweep")
	m.set_shader_parameter("tint", hue)
	s.material_override = m
	return s


func _process(delta: float) -> void:
	left -= delta
	wait -= delta
	for p in _path:
		p[2] += delta
	while not _path.is_empty() and _path[0][2] > LIFE:
		_path.pop_front()
	if wait > 0.0:
		return
	if left > 0.0 and ends.is_valid():
		var e: Array = ends.call()
		if _path.is_empty() or (_path[-1][1] as Vector3).distance_squared_to(e[1]) > 0.0004:
			_path.append([e[0], e[1], 0.0, e[2], delta])
	elif _path.is_empty():
		queue_free()
		return
	_sheet.clear_surfaces()
	if _path.size() < 3:
		return
	_sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(_path.size() - 1, 0, -1):
		var b: Array = _path[i]
		var c: Array = _path[i - 1]
		# Only a moving edge leaves light.
		var quick := smoothstep(5.0, 13.0, (b[1] as Vector3).distance_to(c[1]) / maxf(b[4], 0.001))
		for n in FINE:
			var k := float(n) / FINE
			for side in 2:
				_sheet.surface_set_color(Color(1, 1, 1, quick))
				_sheet.surface_set_uv(Vector2(lerpf(b[2], c[2], k) / LIFE, side))
				_sheet.surface_add_vertex(_round(b[side], b[3], c[side], c[3], k))
	_sheet.surface_end()


## Between two frames a weapon travels round the body, not straight across it.
func _round(a: Vector3, mid_a: Vector3, b: Vector3, mid_b: Vector3, k: float) -> Vector3:
	var p := a - mid_a
	var q := b - mid_b
	var turn := lerp_angle(atan2(p.x, p.z), atan2(q.x, q.z), k)
	var far := lerpf(Vector2(p.x, p.z).length(), Vector2(q.x, q.z).length(), k)
	return mid_a.lerp(mid_b, k) + Vector3(sin(turn) * far, lerpf(p.y, q.y, k), cos(turn) * far)
