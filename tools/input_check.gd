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


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	_ok("the menu shows a champion", main._pick != "")
	for k in Main.LINEUP:
		main.choose(k)
		await _wait(2)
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
	main.start_match()
	await _wait(10)
	_ok("play again starts fresh", main.battle != b and main.battle.world.time < 1.0)
	main.open_menu()
	await _wait(5)
	_ok("and the menu returns", main.battle == null and main._menu_world != null)
	print("%d failed" % _bad)
	quit(1 if _bad else 0)
