class_name Keys
## Which key does what. Players can change any of them in Settings, and the
## screen always names the key they chose.

const NAMES := {
	"ahead": "Move forward", "back": "Move back", "left": "Move left", "right": "Move right",
	"slot0": "Basic attack", "slot1": "First ability", "slot2": "Second ability", "slot3": "Third ability", "slot4": "Ultimate",
	"recall": "Return home", "board": "Scoreboard",
	"gather": "Call allies to your aim", "fall_back": "Call allies back",
}
## Mouse buttons are written as negative numbers.
const DEFAULTS := {
	"ahead": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
	"slot0": -MOUSE_BUTTON_LEFT, "slot1": KEY_Q, "slot2": KEY_E, "slot3": KEY_F, "slot4": KEY_R,
	"recall": KEY_T, "board": KEY_TAB,
	"gather": KEY_G, "fall_back": KEY_V,
}
## The same actions on a controller. Triggers are axes, the rest are buttons.
const PAD := {
	"slot0": ["axis", JOY_AXIS_TRIGGER_RIGHT, "RT"], "slot1": ["button", JOY_BUTTON_LEFT_SHOULDER, "LB"],
	"slot2": ["button", JOY_BUTTON_RIGHT_SHOULDER, "RB"], "slot3": ["button", JOY_BUTTON_A, "A"],
	"slot4": ["axis", JOY_AXIS_TRIGGER_LEFT, "LT"], "recall": ["button", JOY_BUTTON_DPAD_DOWN, "Pad down"],
	"board": ["button", JOY_BUTTON_BACK, "View"],
	"gather": ["button", JOY_BUTTON_RIGHT_STICK, "R3"], "fall_back": ["button", JOY_BUTTON_LEFT_STICK, "L3"],
}
const PAD_VOWS := {JOY_BUTTON_DPAD_LEFT: 1, JOY_BUTTON_DPAD_UP: 2, JOY_BUTTON_DPAD_RIGHT: 3}
const PAD_VOW_NAMES: Array[String] = ["Left", "Up", "Right"]
const MOUSE := {1: "LMB", 2: "RMB", 3: "MMB", 8: "M4", 9: "M5"}
## Never offered, because the game needs them for itself.
const TAKEN: Array[int] = [KEY_ESCAPE, KEY_1, KEY_2, KEY_3]

static var codes := DEFAULTS.duplicate()
## True while the player's last touch was on a controller.
static var pad := false


## Hands every choice to Godot's input map.
static func apply() -> void:
	for action: String in codes:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var code: int = codes[action]
		if code < 0:
			var m := InputEventMouseButton.new()
			m.button_index = -code as MouseButton
			InputMap.action_add_event(action, m)
		else:
			var k := InputEventKey.new()
			k.physical_keycode = code as Key
			InputMap.action_add_event(action, k)
		if PAD.has(action) and PAD[action][0] == "button":
			var j := InputEventJoypadButton.new()
			j.button_index = PAD[action][1]
			InputMap.action_add_event(action, j)


## Lets A press whatever is selected in the menus. Called once at the start.
static func pad_menus() -> void:
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	InputMap.action_add_event("ui_accept", a)


## Notes which device is in use. True when that changed.
static func touched(e: InputEvent) -> bool:
	var was := pad
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4):
		pad = true
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 3.0):
		pad = false
	return pad != was


static func pad_axis(axis: JoyAxis) -> float:
	var most := 0.0
	for id in 4:
		var v := Input.get_joy_axis(id, axis)
		if absf(v) > absf(most):
			most = v
	return most


## A stick with a dead middle and a gentle start.
static func pad_stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	var v := Vector2(pad_axis(x), pad_axis(y))
	var l := v.length()
	return v / l * clampf((l - 0.18) / 0.77, 0.0, 1.0) if l > 0.18 else Vector2.ZERO


## The code of a pressed key or button, or 0 if it cannot be used.
static func code_of(e: InputEvent) -> int:
	if e is InputEventMouseButton and e.pressed and e.button_index in MOUSE:
		return -e.button_index
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode not in TAKEN:
		return e.physical_keycode
	return 0


## Gives an action a new key. Whatever held that key takes the old one.
static func assign(action: String, code: int) -> void:
	for other: String in codes:
		if codes[other] == code:
			codes[other] = codes[action]
	codes[action] = code
	apply()


static func label(action: String) -> String:
	if pad and PAD.has(action):
		return PAD[action][2]
	var code: int = codes[action]
	if code < 0:
		return MOUSE[-code]
	var shown := code
	if DisplayServer.get_name() != "headless":
		shown = DisplayServer.keyboard_get_label_from_physical(code as Key)
	return OS.get_keycode_string(shown if shown else code)
