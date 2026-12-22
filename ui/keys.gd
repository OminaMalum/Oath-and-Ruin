class_name Keys
## Which key does what. Players can change any of them in Settings, and the
## screen always names the key they chose.

const NAMES := {
	"ahead": "Move forward", "back": "Move back", "left": "Move left", "right": "Move right",
	"slot0": "Basic attack", "slot1": "First ability", "slot2": "Second ability", "slot3": "Third ability", "slot4": "Ultimate",
	"recall": "Return home", "board": "Scoreboard",
}
## Mouse buttons are written as negative numbers.
const DEFAULTS := {
	"ahead": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
	"slot0": -MOUSE_BUTTON_LEFT, "slot1": KEY_Q, "slot2": KEY_E, "slot3": KEY_F, "slot4": KEY_R,
	"recall": KEY_T, "board": KEY_TAB,
}
const MOUSE := {1: "LMB", 2: "RMB", 3: "MMB", 8: "M4", 9: "M5"}
## Never offered, because the game needs them for itself.
const TAKEN: Array[int] = [KEY_ESCAPE, KEY_1, KEY_2, KEY_3]

static var codes := DEFAULTS.duplicate()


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
	var code: int = codes[action]
	if code < 0:
		return MOUSE[-code]
	var shown := code
	if DisplayServer.get_name() != "headless":
		shown = DisplayServer.keyboard_get_label_from_physical(code as Key)
	return OS.get_keycode_string(shown if shown else code)
