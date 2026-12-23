extends SceneTree
## Photographs the real game from the player's camera while a bot plays:
## godot --path . --windowed --rendering-driver opengl3 --fixed-fps 30 -s tools/play_shots.gd --
##   out=DIR champ=KEY warp=SECONDS shots=N every=SECONDS seed=N page=menu|settings|pause|results size=1280x720 q=1

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var o := {"out": "/tmp", "champ": "oathwarden", "warp": "60", "shots": "6", "every": "0.5", "seed": "3", "page": "", "size": "960x540", "q": "0", "until": "", "pad": "", "watch": "", "hud": "1.0"}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.load_file()
	Settings.fullscreen = false
	Settings.graphics = int(o.q)
	Settings.champion = o.champ
	Settings.hud = float(o.hud)
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	Settings.graphics = int(o.q)
	main.stage.apply_quality()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var s: PackedStringArray = o.size.split("x")
	root.size = Vector2i(int(s[0]), int(s[1]))
	Keys.pad = o.pad != ""
	if o.page in ["menu", "settings", "keys"]:
		main._pick = ""
		main.choose(o.champ, false)
		if o.page == "settings":
			main.open_settings(Callable())
		elif o.page == "keys":
			main.open_keys(Callable())
		for i in 25:
			await process_frame
		await _save(o, o.page + "_" + o.champ, true)
		return
	if o.page == "opening":
		main.begin_match(o.champ, 2, int(o.seed), false)
		for i in 9:
			RenderingServer.render_loop_enabled = false
			for j in 30:
				await process_frame
			RenderingServer.render_loop_enabled = true
			await _save(o, "opening_%d" % i, i == 8)
		return
	main.begin_match(o.champ, 2, int(o.seed), true, float(o.warp), o.watch != "")
	var b := main.battle
	b.autoplay = true
	if o.page == "pause":
		main.open_pause()
	elif o.page == "vow":
		b.autoplay = false
		b.me.offers.assign([Kits.VOWS.keys().filter(func(v: String) -> bool: return Kits.VOWS[v].get("champion", "") == b.me.key)[int(o.seed) % 2], "hunt", "siege"])
		b.world.time -= 0.0
	elif o.page == "board":
		Input.action_press("board")
	elif o.page == "aim":
		b.autoplay = false
		b.aiming = 1
		Settings.taught = false
	elif o.page == "death":
		b.world._kill(b.world.champions[4], b.me)
		o.page = ""
	elif o.page == "results":
		main.open_results(true)
	elif o.page == "story":
		main.open_results(true)
		for b2: Button in main.find_children("*", "Button", true, false):
			if b2.text == "Match story":
				b2.pressed.emit()
	elif o.page == "struck":
		# Somebody lands the ability named by `until` right on the player.
		for c in b.world.champions:
			for a in c.kit:
				if a.id == o.until and c != b.me:
					c.alive = true
					c.pos = b.me.pos + b.me.facing() * 6.0
					b.world._release(c, a, b.me.pos, Vector2.ZERO)
		o.page = ""
		o.until = ""
	elif o.page == "ember":
		# Stand the player beside an ember about to land.
		b.world.ember_at = b.world.time + float(o.every)
		for i in 3:
			b.world.champions[i].pos = b.world.ember_spot + Vector2(2.0 * i - 2.0, 6.0 + i)
			b.world.champions[i].hp = b.world.champions[i].max_hp
		b.me.yaw = 0.0
		b._settle()
		o.page = ""
	elif o.page == "sworn":
		# Every vow of the champion's own, in the player's hands.
		for v: String in Kits.VOWS:
			if Kits.VOWS[v].get("champion", "") == b.me.key:
				b.me.offers.assign([v])
				b.world.take_vow(b.me, 0)
		b.me.level = Kits.MAX_LEVEL
		o.page = ""
	elif o.page == "court":
		# Stand the player before the Colossus.
		for i in 3:
			b.world.champions[i].pos = Field.COURT + Vector2(-7.0 - i, 2.0 * i - 1.0)
			b.world.champions[i].yaw = -PI / 2
			b.world.champions[i].hp = b.me.max_hp
		b._yaw = -PI / 2
		b.world.colossus_at = 0.0
		o.page = ""
	elif o.page == "hurt":
		for i in [3, 4]:
			b.hud.on_event("hit", {"unit": b.me, "by": b.world.champions[i], "amount": 160.0, "big": true, "ability": b.me.kit[0]})
		b.hud.on_event("tower_lock", {"target": b.me})
	elif o.page == "tower":
		b.world.champions[0].pos = Field.TOWERS[0] * Vector2(1, -1) + Vector2(3.0, 11.0)
		b.me.hp = b.me.max_hp
		b.me.yaw = 0.0
		b._settle()
		b.world._kill(null, b.world.towers[1][0])
		o.page = ""
	elif o.page == "win":
		for t: Unit in b.world.towers[1]:
			b.world._kill(null, t)
		b.world._kill(b.me, b.world.cores[1])
		for i in 6:
			RenderingServer.render_loop_enabled = false
			for j in 24:
				await process_frame
			RenderingServer.render_loop_enabled = true
			await _save(o, "win_%d" % i, i == 5)
		return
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
	print("%s: %d calls, %dk triangles, %d objects" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	if last:
		quit()
