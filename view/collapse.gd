class_name Collapse
extends Node3D
## A tower coming down: it shudders, its upper half tips over the broken edge,
## the crown tears loose on the way, and all of it bursts on the paving.
## The stump stays for the rest of the match. Only for the eye: nothing here blocks.

const SHUDDER := 0.35
const EDGE := 1.9  ## Where the shaft breaks, as cut in tools/blender/stage_kit.py.
const CROWN := 4.6

var fx: Fx
var way := Vector3.FORWARD
var hue := Color.WHITE
var landed := Callable()

var _t := 0.0
var _lean := 0.0
var _pace := 0.45
var _nod := 0.0
var _down := false
var _shaft := Node3D.new()
var _crown := Node3D.new()


func _ready() -> void:
	var stump := MeshInstance3D.new()
	stump.mesh = Stage.piece("tower_stump")
	_dress(stump, 0.0)
	add_child(stump)
	_part(_shaft, self, way * 1.0 + Vector3(0, EDGE, 0), Vector3.ZERO, "tower_mid")
	_part(_crown, _shaft, way * 1.2 + Vector3(0, CROWN, 0), _shaft.position, "tower_crown")
	fx.dust(global_position + Vector3(0, EDGE, 0), 16, 1.8, 3.5)
	fx.add_child(Shards.make(global_position + Vector3(0, EDGE, 0), Stage.rock(), 14, 6.0, 0.5, 5.0))


## Hangs a piece so that it turns round `hinge`, a point of the standing tower.
func _part(pivot: Node3D, on: Node3D, hinge: Vector3, base: Vector3, piece: String) -> void:
	pivot.position = hinge - base
	var m := MeshInstance3D.new()
	m.mesh = Stage.piece(piece)
	m.position = -hinge
	_dress(m, 1.2)
	pivot.add_child(m)
	on.add_child(pivot)


## The windows glow in the side's colour while they fall; in the stump they are out.
func _dress(m: MeshInstance3D, power: float) -> void:
	for i in m.mesh.get_surface_count():
		if m.mesh.surface_get_material(i) == Stage.glow(Color(0.75, 0.62, 1.0)):
			m.set_surface_override_material(i, Stage.gem(hue, power) if power > 0.0 else Stage.rock())


func _process(delta: float) -> void:
	if _down:
		return
	_t += delta
	var axis := Vector3.UP.cross(way).normalized()
	if _t < SHUDDER:
		_shaft.rotation = Vector3(sin(_t * 71.0), 0.0, sin(_t * 59.0)) * 0.012
		return
	# Slow to start and then all at once, as a tall thing falls.
	_pace += 3.4 * sin(_lean + 0.12) * delta
	_lean += _pace * delta
	if _lean > 0.55:
		_nod = minf(_nod + (_pace * 0.55) * delta, 0.7)
	_shaft.basis = Basis(axis, _lean)
	_crown.basis = Basis(axis, _nod)
	if _lean > 1.85:
		_burst()


func _burst() -> void:
	_down = true
	_shaft.visible = false
	var at := global_position
	for i in 3:
		var p := at + way * (2.4 + i * 1.9)
		fx.dust(p + Vector3(0, 0.4, 0), 22, 3.0, 5.5)
		fx.add_child(Shards.make(p + Vector3(0, 0.9, 0), Stage.rock(), 16, 7.5, 1.15 - i * 0.15, 6.0))
		var heap := MeshInstance3D.new()
		heap.mesh = Stage.piece("rubble_a" if i % 2 else "rubble_b")
		heap.position = way * (2.6 + i * 1.7) + Vector3(0, -0.1, 0)
		heap.rotation.y = i * 2.1
		heap.scale = Vector3.ONE * (0.9 - i * 0.12)
		add_child(heap)
		# What lies on the road sinks away, so nothing there looks like cover.
		var t := heap.create_tween()
		t.tween_property(heap, "position:y", -1.6, 2.0).set_delay(6.0)
		t.tween_callback(heap.queue_free)
	fx.add_child(Shards.make(at + way * 5.2 + Vector3(0, 0.8, 0), Stage.gem(hue, 1.8), 12, 8.0, 0.5, 5.0))
	fx.flash(at + way * 5.0 + Vector3(0, 1.2, 0), hue, 5.0, 11.0, 0.4)
	fx.scar(at + way * 4.4, 3.4, hue, atan2(-way.x, -way.z), false, 8.0)
	fx.ring(at + way * 4.0, 7.5, hue, 0.6)
	if landed.is_valid():
		landed.call()
