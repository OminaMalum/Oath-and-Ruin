class_name Shards
extends MultiMeshInstance3D
## Broken pieces that fly, bounce on the floor, settle, and sink away.

const GRAVITY := 15.0

var _pos: Array[Vector3] = []
var _vel: Array[Vector3] = []
var _turn: Array[Basis] = []
var _axis: Array[Vector3] = []
var _spin: Array[float] = []
var _size: Array[Vector3] = []
var _t := 0.0
var _stay := 0.0


## Throws count pieces of a material out from a point in the world.
static func make(at: Vector3, material: Material, count: int, speed: float, size: float, stay := 3.5) -> Shards:
	var s := Shards.new()
	s._stay = stay
	# Two four sided cones, point to point: a rough splinter from any side.
	var piece := SphereMesh.new()
	piece.radius = 0.5
	piece.height = 1.0
	piece.radial_segments = 5
	piece.rings = 1
	piece.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = piece
	mm.instance_count = count
	s.multimesh = mm
	s.custom_aabb = AABB(Vector3(-16, -2, -16), Vector3(32, 18, 32))
	s.position = Vector3(at.x, 0, at.z)
	for i in count:
		var out := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.2), randf_range(-1, 1)).normalized()
		s._pos.append(Vector3(0, at.y, 0) + out * randf_range(0.1, 0.8))
		s._vel.append(out * speed * randf_range(0.35, 1.0))
		s._turn.append(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU))
		s._axis.append(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.3).normalized())
		s._spin.append(randf_range(3.0, 11.0))
		var k := size * randf_range(0.4, 1.0)
		s._size.append(Vector3(k * randf_range(0.35, 0.7), k, k * randf_range(0.35, 0.7)))
	s._place()
	return s


func _process(delta: float) -> void:
	_t += delta
	if _t > _stay + 1.0:
		queue_free()
		return
	for i in _pos.size():
		var low := _size[i].x * 0.4
		_vel[i].y -= GRAVITY * delta
		_pos[i] += _vel[i] * delta
		if _pos[i].y < low:
			_pos[i].y = low
			_vel[i] = Vector3(_vel[i].x * 0.55, absf(_vel[i].y) * 0.34, _vel[i].z * 0.55)
			_spin[i] *= 0.5
			if _vel[i].y < 0.7:
				_vel[i] = Vector3.ZERO
				_spin[i] = 0.0
		if _spin[i] > 0.0:
			_turn[i] = Basis(_axis[i], _spin[i] * delta) * _turn[i]
	_place()


func _place() -> void:
	var left := clampf(_stay + 1.0 - _t, 0.0, 1.0)
	for i in _pos.size():
		multimesh.set_instance_transform(i, Transform3D(_turn[i].orthonormalized().scaled_local(_size[i] * maxf(left, 0.001)), _pos[i]))
