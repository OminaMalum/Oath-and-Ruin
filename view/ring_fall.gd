class_name RingFall
extends Node3D
## The end of a match: the ring of an Oathstone cracks through and its two
## halves come down one after the other, on either side of the steps.

const HINGE := 2.3  ## Where the ring breaks from its foot, as cut in tools/blender/stage_kit.py.

var fx: Fx
var hue := Color.WHITE
var struck := Callable()  ## Called with the place where a half hits the ground.

var _t := 0.0
var _half: Array[Node3D] = []
var _lean := [0.0, 0.0]
var _pace := [0.0, 0.0]


func _ready() -> void:
	var foot := MeshInstance3D.new()
	foot.mesh = Stage.piece("core_foot")
	add_child(foot)
	_dress(foot)
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.75, HINGE, 0)
		var m := MeshInstance3D.new()
		m.mesh = Stage.piece("core_left" if side < 0.0 else "core_right")
		m.position = -pivot.position
		pivot.add_child(m)
		_dress(m)
		add_child(pivot)
		_half.append(pivot)


func _dress(m: MeshInstance3D) -> void:
	for i in m.mesh.get_surface_count():
		if m.mesh.surface_get_material(i) == Stage.glow(Color(0.75, 0.62, 1.0)):
			m.set_surface_override_material(i, Stage.gem(hue, 1.2))


func _process(delta: float) -> void:
	_t += delta
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var since := _t - (0.30 if i == 0 else 0.75)
		if since < 0.0:
			_half[i].rotation.z = sin(_t * 67.0 + i) * 0.006
			continue
		# How far it can tip before its rim lies on the paving.
		if _lean[i] >= 1.92 and absf(_pace[i]) < 0.35:
			continue
		_pace[i] += 3.6 * sin(_lean[i] + 0.16) * delta
		_lean[i] += _pace[i] * delta
		if _lean[i] >= 1.92:
			_lean[i] = 1.92
			if _pace[i] > 0.6:
				var at := global_position + Vector3(side * 3.6, 0.3, 0)
				fx.dust(at, 26, 3.0, 5.0)
				fx.add_child(Shards.make(at + Vector3(0, 0.5, 0), Stage.rock(), 14, 6.0, 0.7, 6.0))
				if struck.is_valid():
					struck.call(at)
			_pace[i] *= -0.16
		_half[i].rotation = Vector3(0.10 * _lean[i], 0.12 * side * _lean[i], -side * _lean[i])
