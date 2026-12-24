extends SceneTree
## The sheet a champion is judged from: front, three quarters, side and back
## large, then the size they really have in play. Needs a display:
## godot --path . --rendering-driver opengl3 --fixed-fps 30 -s tools/turntable.gd -- champion out.jpg [team]

const CELL := Vector2i(560, 900)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = CELL
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.30, 0.31, 0.33)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.66, 0.68, 0.78)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.add_child(env)
	for l: Array in [[Vector3(-38, 40, 0), Color(1, 0.84, 0.62), 2.0], [Vector3(-25, -150, 0), Color(0.7, 0.8, 1.0), 0.7]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_color = l[1]
		sun.light_energy = l[2]
		sun.shadow_enabled = l[2] > 1.0
		world.add_child(sun)
	root.msaa_3d = Viewport.MSAA_4X
	var f := Figure.make(args[0], int(args[2]) if args.size() > 2 else 0)
	world.add_child(f)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = 24
	var tall: float = Figure.SCALE[args[0]] * 1.85
	var sheet := Image.create(CELL.x * 5, CELL.y, false, Image.FORMAT_RGB8)
	# degrees round the figure, distance in body heights, eye height
	var views := [[180.0, 2.75, 0.55], [142.0, 2.75, 0.6], [90.0, 2.75, 0.55], [0.0, 2.75, 0.6], [8.0, 7.0, 2.2]]
	RenderingServer.render_loop_enabled = false
	for i in 40:
		f.stride(Vector2.ZERO, 1 / 30.0)
		await process_frame
	RenderingServer.render_loop_enabled = true
	for i in views.size():
		var v: Array = views[i]
		cam.position = Vector3(0, tall * v[2], tall * v[1]).rotated(Vector3.UP, deg_to_rad(v[0]))
		cam.look_at(Vector3(0, tall * 0.5, 0))
		await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, 0))
	sheet.save_jpg(args[1], 0.92)
	quit()
