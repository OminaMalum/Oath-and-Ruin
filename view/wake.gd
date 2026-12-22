class_name Wake
extends MeshInstance3D
## A sheet of light that hangs in the air along the path of a dash.

const LIFE := 0.34

var body: Node3D
var low := 0.25
var high := 1.75
var running := true
var _path: Array[Vector4] = []  ## Where the body was, and how long ago.
var _sheet := ImmediateMesh.new()


static func make(on: Node3D, hue: Color) -> Wake:
	var w := Wake.new()
	w.body = on
	w.mesh = w._sheet
	w.top_level = true
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.custom_aabb = AABB(Vector3(-60, -2, -100), Vector3(120, 14, 200))
	var m := Fx.shader("wake")
	m.set_shader_parameter("tint", hue)
	w.material_override = m
	return w


func _process(delta: float) -> void:
	for i in _path.size():
		_path[i].w += delta
	while not _path.is_empty() and _path[0].w > LIFE:
		_path.pop_front()
	if running and is_instance_valid(body):
		var p := body.global_position
		_path.append(Vector4(p.x, p.y, p.z, 0.0))
	elif _path.is_empty():
		queue_free()
		return
	_sheet.clear_surfaces()
	if _path.size() < 2:
		return
	_sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(_path.size() - 1, -1, -1):
		var p := _path[i]
		var k := clampf(p.w / LIFE, 0.0, 1.0)
		for side: float in [0.0, 1.0]:
			_sheet.surface_set_uv(Vector2(k, side))
			_sheet.surface_add_vertex(Vector3(p.x, p.y + lerpf(low + k * 0.3, high - k * 0.4, side), p.z))
	_sheet.surface_end()
