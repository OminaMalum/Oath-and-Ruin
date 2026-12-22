extends SceneTree
## Plays with a pretend keyboard and mouse, through the real menu. Needs a display.

var _bad := 0


func _init() -> void:
	_run.call_deferred()


func _ok(what: String, yes: bool) -> void:
	print("ok      " if yes else "FAILED  ", what)
	_bad += 0 if yes else 1


func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _mouse(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = Vector2(400, 300)
	Input.parse_input_event(e)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


func _stick(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func _controller(main: Main, b: Battle) -> void:
	var me := b.me
	for i in 5:
		me.cooldowns[i] = 0.0
	me.pos = me.home * 0.8
	var from := me.pos
	var ahead := Vector2(-sin(b._yaw), -cos(b._yaw))
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(30)
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	_ok("the left stick walks", (me.pos - from).dot(ahead) > 1.5)
	_ok("the screen names the controller's buttons", Keys.label("slot1") == "LB")
	var yaw := b._yaw
	_stick(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(20)
	_stick(JOY_AXIS_RIGHT_X, 0.0)
	_ok("the right stick looks", absf(angle_difference(yaw, b._yaw)) > 0.5)
	_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _wait(4)
	_ok("holding LB aims", b.aiming == 1)
	_button(JOY_BUTTON_LEFT_SHOULDER, false)
	await _wait(6)
	_ok("letting go casts", me.cooldowns[1] > 1.0)
	await _wait(60)
	_stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(8)
	_stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_ok("the right trigger attacks", me.cooldowns[0] > 0.0)
	_button(JOY_BUTTON_START, true)
	_button(JOY_BUTTON_START, false)
	await _wait(4)
	_ok("Menu pauses and selects a button", paused and root.gui_get_focus_owner() is Button)
	_button(JOY_BUTTON_A, true)
	_button(JOY_BUTTON_A, false)
	await _wait(4)
	_ok("A presses it", not paused)
	_key(KEY_W, true)
	_key(KEY_W, false)
	await _wait(2)
	_ok("and a key gives the keyboard back", Keys.label("slot1") == "Q")


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	_ok("the menu shows a champion", main._pick != "")
	for k in Main.LINEUP:
		main.choose(k)
		await _wait(2)
		var card: Control = main._page.get_node("Card")
		_ok("the card of %s fits the screen" % k, card.position.y >= 8.0 and card.position.y + card.size.y <= main._page.size.y - 8.0)
	main.choose("ruinscribe")
	main.start_match()
	await _wait(10)
	var b := main.battle
	var me := b.me
	_ok("the picked champion is played", me.key == "ruinscribe" and not me.is_bot)
	_ok("the mouse is held", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	_ok("the match waits for the opening", b.opening != null and b.world.time == 0.0)
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	await _wait(5)
	_ok("any key skips it", b.opening == null and b.hud.visible and b.camera.current)
	var from := me.pos
	_key(KEY_W, true)
	await _wait(40)
	_key(KEY_W, false)
	_ok("W walks toward the enemy", me.pos.y < from.y - 2.0)
	from = me.pos
	_key(KEY_D, true)
	await _wait(20)
	_key(KEY_D, false)
	_ok("D walks right", me.pos.x > from.x + 0.8)
	await _wait(3)
	var yaw := b._yaw
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(120, 0)
	Input.parse_input_event(m)
	await _wait(3)
	_ok("the mouse turns the camera", b._yaw < yaw - 0.1)
	_key(KEY_Q, true)
	await _wait(5)
	_ok("holding Q shows its reach", b.aiming == 1 and b._reticle != null and me.cooldowns[1] <= 0.0)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _wait(3)
	_key(KEY_Q, false)
	await _wait(10)
	_ok("right mouse cancels it", b.aiming == -1 and me.cooldowns[1] <= 0.0)
	_key(KEY_Q, true)
	await _wait(5)
	_key(KEY_Q, false)
	await _wait(10)
	_ok("releasing Q casts", me.cooldowns[1] > 0.0)
	await _wait(40)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _wait(12)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_ok("left mouse attacks", me.cooldowns[0] > 0.0)
	_key(KEY_G, true)
	_key(KEY_G, false)
	await _wait(4)
	_ok("G calls the allies", not b.pinged.is_empty() and b.world.plea_for(b.world.champions[1]) != null)
	_key(KEY_R, true)
	await _wait(3)
	_key(KEY_R, false)
	_ok("R waits for level four", b.aiming == -1 and me.cooldowns[4] <= 0.0)
	b.world._gain_xp(me, 140.0)
	await _wait(3)
	_key(KEY_2, true)
	_key(KEY_2, false)
	await _wait(5)
	_ok("2 swears the second vow", me.vows.size() == 1 and me.offers.is_empty())
	await _controller(main, b)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _wait(3)
	var t := b.world.time
	await _wait(10)
	_ok("Esc pauses", paused and b.world.time == t and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	main.open_settings(main.open_pause)
	await _wait(2)
	main.open_keys(main.open_pause)
	await _wait(2)
	var box: KeyButton = main._page.find_children("*", "KeyButton", true, false)[5]
	box.pressed.emit()
	_key(KEY_E, true)
	_key(KEY_E, false)
	await _wait(3)
	_ok("a new key is taken", Keys.codes.slot1 == KEY_E and Keys.label("slot1") == "E")
	_ok("and the old holder swaps", Keys.codes.slot2 == KEY_Q)
	_ok("the input map follows", InputMap.action_get_events("slot1")[0].physical_keycode == KEY_E)
	Keys.codes = Keys.DEFAULTS.duplicate()
	Keys.apply()
	await _wait(2)
	main.open_pause()
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _wait(5)
	_ok("Esc again resumes", not paused and b.world.time > t)
	b.world._kill(b.world.champions[3], me)
	await _wait(5)
	_ok("falling greys the screen and waits", not me.alive and me.respawn > 0.0)
	await _wait(int(me.respawn * 60) + 200)
	_ok("and she comes back", me.alive)
	for tower: Unit in b.world.towers[1]:
		b.world._kill(null, tower)
	b.world._hurt(me, b.world.cores[1], 1e6, me.kit[0])
	await _wait(400)
	_ok("winning opens the results", b._over < 0.0 and main._page.get_child_count() > 1)
	_ok("and the winners take a bow", main._hall_cast.size() == 3 and main._hall_cast[1].key == "ruinscribe")
	main.start_match()
	await _wait(10)
	_ok("play again starts fresh", main.battle != b and main.battle.world.time < 1.0)
	main.open_menu()
	await _wait(5)
	_ok("and the menu returns", main.battle == null and main._menu_world != null)
	main.watch_match()
	await _wait(5)
	var seen := main.battle
	_ok("watching starts with two bot teams", seen.watcher != null and seen.me.is_bot)
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	await _wait(5)
	_key(KEY_5, true)
	_key(KEY_5, false)
	await _wait(5)
	_ok("5 follows the fifth champion", seen.me == seen.world.champions[4] and not seen.watcher.directing)
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	seen.world._kill(null, seen.me)
	await _wait(150)
	_ok("the auto camera leaves the fallen", seen.watcher.directing and seen.me.alive)
	main.open_menu()
	await _wait(5)
	main.practice()
	await _wait(30)
	var yard := main.battle
	_ok("the practice yard opens at full strength", yard.world.practice and yard.me.level == Kits.MAX_LEVEL and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	main.open_pause()
	await _wait(2)
	main.open_menu()
	await _wait(5)
	print("%d failed" % _bad)
	quit(1 if _bad else 0)
