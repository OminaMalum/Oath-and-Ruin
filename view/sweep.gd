class_name Sweep
extends MeshInstance3D
## The ribbon a weapon cuts through the air, drawn from where it really was.

const LIFE := 0.16
const FINE := 14  ## Pieces between two frames, so a fast swing stays round.

var life := LIFE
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
	s.process_priority = 10  # After the bodies have moved, so the light ends at the blade.
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.custom_aabb = AABB(Vector3(-60, -2, -100), Vector3(120, 14, 200))
	var m := Fx.shader("sweep")
	m.set_shader_parameter("tint", hue)
	if windup < 0.2:
		s.life = 0.15
		s.left = windup + 0.2
	s.material_override = m
	return s


func _process(delta: float) -> void:
	left -= delta
	wait -= delta
	for p in _path:
		p[2] += delta
	while not _path.is_empty() and _path[0][2] > life:
		_path.pop_front()
	if wait > 0.0:
		return
	if left > 0.0 and ends.is_valid():
		var e: Array = ends.call()
		if _path.is_empty() or (_path[-1][1] as Vector3).distance_squared_to(e[1]) > 0.0001:
			_path.append([e[0], e[1], 0.0, e[2], delta])
	elif _path.is_empty():
		queue_free()
		return
	_sheet.clear_surfaces()
	if _path.size() < 3:
		return
	# Only a moving edge leaves light, and what it leaves stays joined to the
	# blade while the arm slows down.
	var quick: Array[float] = [0.0]
	for i in range(1, _path.size()):
		var fast := smoothstep(5.0, 13.0, (_path[i][1] as Vector3).distance_to(_path[i - 1][1]) / maxf(_path[i][4], 0.001))
		quick.append(maxf(fast, quick[-1] * 0.88))
	_sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(_path.size() - 1, 0, -1):
		var b: Array = _path[i]
		var c: Array = _path[i - 1]
		for n in FINE:
			var k := float(n) / FINE
			for side in 2:
				_sheet.surface_set_color(Color(1, 1, 1, lerpf(quick[i], quick[i - 1], k)))
				_sheet.surface_set_uv(Vector2(lerpf(b[2], c[2], k) / life, side))
				_sheet.surface_add_vertex(_curve(i, side, k))
	_sheet.surface_end()


## Between two frames a weapon travels on a curve, never straight across. The
## points either side bend it, measured from the body so a dash does not smear it.
func _curve(i: int, side: int, k: float) -> Vector3:
	var b: Array = _path[i]
	var c: Array = _path[i - 1]
	var before: Array = _path[mini(i + 1, _path.size() - 1)]
	var after: Array = _path[maxi(i - 2, 0)]
	var p: Vector3 = b[side] - b[3]
	var q: Vector3 = c[side] - c[3]
	var at := p.cubic_interpolate(q, before[side] - before[3], after[side] - after[3], k)
	# Keep the reach: a curve through few points likes to cut the corner.
	var far := lerpf(p.length(), q.length(), k)
	return (b[3] as Vector3).lerp(c[3], k) + at.normalized() * lerpf(at.length(), far, 0.8)
