extends SceneTree
## Photographs the real game from the player's camera while a bot plays:
## godot --path . --windowed --rendering-driver opengl3 --fixed-fps 30 -s tools/play_shots.gd --
##   out=DIR champ=KEY warp=SECONDS shots=N every=SECONDS seed=N page=menu|settings|pause|results size=1280x720 q=1

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var o := {"out": "/tmp", "champ": "oathwarden", "warp": "60", "shots": "6", "every": "0.5", "seed": "3", "page": "", "size": "960x540", "q": "0", "until": ""}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.load_file()
	Settings.fullscreen = false
	Settings.graphics = int(o.q)
	Settings.champion = o.champ
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	Settings.graphics = int(o.q)
	main.stage.apply_quality()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var s: PackedStringArray = o.size.split("x")
	root.size = Vector2i(int(s[0]), int(s[1]))
	if o.page in ["menu", "settings"]:
		main._pick = ""
		main.choose(o.champ, false)
		if o.page == "settings":
			main.open_settings(Callable())
		for i in 25:
			await process_frame
		await _save(o, o.page + "_" + o.champ, true)
		return
	main.begin_match(o.champ, 2, int(o.seed), true, float(o.warp))
	var b := main.battle
	b.autoplay = true
	if o.page == "pause":
		main.open_pause()
	elif o.page == "vow":
		b.autoplay = false
		b.me.offers = ["blood", "hunt", "siege"]
		b.world.time -= 0.0
	elif o.page == "board":
		Input.action_press("board")
	elif o.page == "aim":
		b.autoplay = false
		b.aiming = 1
	elif o.page == "results":
		main.open_results(true)
	if o.page:
		for i in 6:
			await process_frame
		await _save(o, o.page, true)
		return
	if o.until:
		# Skip ahead without drawing until the player starts that ability.
		var hit := [false]
		b.world.event.connect(func(what: String, d: Dictionary) -> void:
			if what == "begin" and d.unit == b.me and d.ability.id == o.until:
				hit[0] = true)
		var n := 0
		RenderingServer.render_loop_enabled = false
		while not hit[0] and n < 20000:
			n += 1
			await process_frame
		RenderingServer.render_loop_enabled = true
	for i in int(o.shots):
		var t := b.world.time
		while b.world.time < t + float(o.every) and b.world.winner < 0:
			RenderingServer.render_loop_enabled = b.world.time > t + float(o.every) - 0.05
			await process_frame
		RenderingServer.render_loop_enabled = true
		await _save(o, "%s_%d" % [o.champ + o.until, i], false)
	quit()


func _save(o: Dictionary, name: String, last: bool) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [o.out, name], 0.9)
	if last:
		quit()
