class_name Opening
extends CanvasLayer
## Three short shots before a match: the stone to break, the towers in the
## way, and the player's champion. Any key or click skips it.

signal done

## From, to, look from, look to, seconds, title, line.
const SHOTS := [
	[Vector3(6.6, 1.0, -51.5), Vector3(4.4, 2.0, -55.0), Vector3(0, 3.6, -66), Vector3(0, 3.9, -66), 3.0, "Break their Oathstone", "Whoever breaks the other side's stone wins the match"],
	[Vector3(6.6, 5.4, 6.0), Vector3(3.6, 2.6, -4.0), Vector3(3.6, 6.4, -24), Vector3(5.2, 5.6, -24), 3.0, "Two towers stand in the way", "Walk behind your soldiers and the towers aim at them"],
]
const FADE := 0.22

var battle: Battle
var _t := 0.0
var _shot := 0
var _face: Control
var _camera: Camera3D


func _ready() -> void:
	layer = 20
	_face = Control.new()
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_paint)
	add_child(_face)
	_camera = Camera3D.new()
	_camera.fov = 46.0
	_camera.near = 0.08
	_camera.far = 420.0
	add_child(_camera)
	_camera.make_current()
	battle.hud.visible = false
	_rings(false)
	_place()


func _shot_now() -> Array:
	if _shot < SHOTS.size():
		return SHOTS[_shot]
	# The champion turned to the camera, with the Oathstone and the road behind.
	# The sun stands on this side, so nobody is filmed against the light.
	var me := battle.me
	var at := Vector3(me.pos.x, 0, me.pos.y)
	var f := -Vector3(me.facing().x, 0, me.facing().y)
	var r := Vector3(-f.z, 0, f.x)
	var info: Dictionary = Kits.CHAMPIONS[me.key]
	return [at + f * 5.2 + r * 1.5 + Vector3(0, 0.6, 0), at + f * 3.7 + r * 0.9 + Vector3(0, 1.15, 0), at + r * 0.7 + Vector3(0, 1.35, 0), at + r * 0.55 + Vector3(0, 1.3, 0), 3.2, info.title, info.line]


## A warm key from the front and the team's colour round the edge, as on a film set.
func _light_hero() -> void:
	var me := battle.me
	var at := Vector3(me.pos.x, 0, me.pos.y)
	var f := -Vector3(me.facing().x, 0, me.facing().y)
	var r := Vector3(-f.z, 0, f.x)
	for lamp: Array in [[f * 2.4 + r * 2.0 + Vector3(0, 2.9, 0), Color(1.0, 0.84, 0.64), 2.6, 4.6], [f * -0.9 - r * 0.9 + Vector3(0, 2.3, 0), Figure.GLOW[me.team], 5.0, 1.9], [f * -0.8 + r * 1.1 + Vector3(0, 1.6, 0), Color(1.0, 0.7, 0.4), 3.5, 1.9]]:
		var l := OmniLight3D.new()
		l.position = at + lamp[0]
		l.light_color = lamp[1]
		l.light_energy = lamp[2]
		l.omni_range = lamp[3]
		add_child(l)


func _process(delta: float) -> void:
	_t += delta
	if _t >= _shot_now()[4]:
		_t = 0.0
		_shot += 1
		if _shot > SHOTS.size():
			finish()
			return
		if _shot == SHOTS.size():
			_light_hero()
			_turn(PI)
			battle.sounds.ear("flourish", -10.0)
			battle.views[battle.me.id].figure.act(Main.FLOURISH[battle.me.key][0], Main.FLOURISH[battle.me.key][1], 0.5)
	_place()
	_face.queue_redraw()


func _place() -> void:
	var s := _shot_now()
	var k := _t / float(s[4])
	k = lerpf(k, smoothstep(0.0, 1.0, k), 0.5)
	_camera.position = (s[0] as Vector3).lerp(s[1], k)
	_camera.look_at((s[2] as Vector3).lerp(s[3], k))


func _unhandled_input(e: InputEvent) -> void:
	if (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton) and e.is_pressed() and not e.is_echo():
		if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_START:
			return
		if e is InputEventKey and e.physical_keycode == KEY_ESCAPE:
			return
		get_viewport().set_input_as_handled()
		finish()


func _turn(by: float) -> void:
	for c in battle.world.champions:
		(battle.views[c.id] as UnitView).turn = by


func _rings(on: bool) -> void:
	for c in battle.world.champions:
		(battle.views[c.id] as UnitView).show_ring(on)


func finish() -> void:
	battle.hud.visible = true
	_rings(true)
	_turn(0.0)
	battle.camera.make_current()
	done.emit()
	queue_free()


func _paint() -> void:
	var size := _face.size
	var s := _shot_now()
	var top := size.y * 0.09
	var low := size.y * 0.19
	var y := size.y - low
	_face.draw_rect(Rect2(0, 0, size.x, top), Color.BLACK)
	_face.draw_rect(Rect2(0, y, size.x, low), Color.BLACK)
	var k := clampf((_t - 0.15) * 3.0, 0.0, 1.0)
	Look.text(_face, Look.title, Vector2(size.x / 2, y + low * 0.44), s[5], 76, Color(Look.IVORY, k), 1, false)
	Look.text(_face, Look.body, Vector2(size.x / 2, y + low * 0.74), s[6], 34, Color(Look.IVORY, k), 1, false)
	Look.text(_face, Look.bold, Vector2(size.x * 0.97, top * 0.62), "Any key to skip", 26, Look.DIM, 2, false)
	var dark := maxf(1.0 - _t / FADE, 1.0 - (float(s[4]) - _t) / FADE)
	if dark > 0.0:
		_face.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, clampf(dark, 0.0, 1.0)))
