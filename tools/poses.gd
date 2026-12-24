extends SceneTree
## Contact sheet of one figure in motion. Needs a display (xvfb-run):
## godot --path . --rendering-driver opengl3 --fixed-fps 30 -s tools/poses.gd -- figure out.png [front]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(300, 380)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.36, 0.38, 0.42)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.68, 0.8)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 60, 0)
	sun.light_color = Color(1, 0.88, 0.7)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	world.add_child(sun)
	var f := Figure.make(args[0], 0)
	world.add_child(f)
	var cam := Camera3D.new()
	world.add_child(cam)
	var tall: float = Figure.SCALE[args[0]] * 1.85
	var front := args.size() > 2
	cam.fov = 32
	cam.position = Vector3(tall * 0.9, tall * 0.75, tall * (-1.75 if front else 1.75))
	cam.look_at(Vector3(0, tall * 0.5, 0))
	# name, velocity, clip, moment, lead, times to photograph
	var moves := [
		["idle", Vector2.ZERO, "", 0, 0, [0.9]], ["run", Vector2(0, 6), "", 0, 0, [0.7, 0.85, 1.0]],
		["strafe", Vector2(6, 0), "", 0, 0, [0.8]], ["back", Vector2(0, -6), "", 0, 0, [0.8]],
	]
	if args[0] in Kits.ABILITIES:
		for a in Kits.abilities(args[0]):
			moves.append([a.id, Vector2.ZERO, a.clip, a.clip_at, a.windup, [a.windup * 0.6, a.windup + 0.02, a.windup + 0.16]])
		moves.append(["run+hit", Vector2(0, 6), Kits.abilities(args[0])[0].clip, Kits.abilities(args[0])[0].clip_at, 0.24, [0.24]])
	else:
		var a := Kits.attack(args[0])
		moves.append([a.id, Vector2.ZERO, a.clip, a.clip_at, a.windup, [a.windup * 0.6, a.windup, a.windup + 0.16]])
	moves.append(["death", Vector2.ZERO, "die", 0, 0, [0.5, 1.6]])
	var shots: Array[Image] = []
	for m: Array in moves:
		RenderingServer.render_loop_enabled = false  # only draw what is kept
		f.rise()
		var warm := 0.0
		while warm < 0.7:
			f.stride(m[1], 1 / 30.0)
			f.posture.bow = 0.0
			warm += 1 / 30.0
			await process_frame
		if m[2] == "die":
			f.die()
		elif m[2] == "bow":
			pass
		elif m[2] != "":
			f.act(m[2], m[3], m[4])
		var t := 0.0
		for at: float in m[5]:
			while t < at:
				t += 1 / 30.0
				f.stride(m[1], 1 / 30.0)
				if m[2] == "bow":
					f.posture.bow = minf(1.0, t / 0.1)
					f.posture.draw = clampf(t / float(m[4]), 0, 1) if t < float(m[4]) else 0.0
					f.arrow.visible = t < float(m[4])
				elif m[4] > 0 and t >= float(m[4]):
					f.follow_through()
				await process_frame
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			shots.append(root.get_texture().get_image())
			RenderingServer.render_loop_enabled = false
	var cols := 8
	var sheet := Image.create(300 * cols, 380 * ceili(shots.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in shots.size():
		shots[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shots[i], Rect2i(0, 0, 300, 380), Vector2i(i % cols * 300, i / cols * 380))
	sheet.save_png(args[1])
	quit()
