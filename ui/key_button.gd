class_name KeyButton
extends Button
## Shows the key of one action. Click it and it takes the next key pressed.

signal changed

var action := ""
var _waiting := false


func _ready() -> void:
	text = Keys.label(action)
	focus_mode = Control.FOCUS_NONE
	pressed.connect(func() -> void:
		_waiting = true
		text = "Press a key")


func _input(e: InputEvent) -> void:
	if not _waiting:
		return
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		_waiting = false
		text = Keys.label(action)
		get_viewport().set_input_as_handled()
		return
	var code := Keys.code_of(e)
	if code == 0:
		return
	get_viewport().set_input_as_handled()
	_waiting = false
	Keys.assign(action, code)
	changed.emit()
