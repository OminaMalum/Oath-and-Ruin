extends SceneTree
## Renders a head and shoulders of every champion for the screen. Needs a display:
## godot --path . --rendering-driver opengl3 -s tools/portraits.gd

const SIZE := 256
## Height above the neck to look at, distance, turn of the body, and how far
## the lens stands above that point.
const FRAME := {
	"oathwarden": [0.15, 1.30, 24.0, 0.05], "ruinscribe": [0.07, 0.92, 24.0, 0.05], "thornwright": [0.12, 1.25, 24.0, 0.05],
	"lanternkeeper": [0.08, 1.15, 20.0, -0.16], "ashrunner": [0.05, 1.0, 20.0, 0.04], "chainbound": [0.11, 1.12, 22.0, 0.05],
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/ui/portraits")
	root.size = Vector2i(SIZE * 2, SIZE * 2)
	root.msaa_3d = Viewport.MSAA_4X
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.62, 0.78)
	env.environment.ambient_light_energy = 0.75
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(env)
	for l: Array in [[Vector3(-30, 150, 0), Color(1.0, 0.86, 0.68), 2.0], [Vector3(-20, -30, 0), Color(1.0, 0.75, 0.45), 1.6]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_color = l[1]
		sun.light_energy = l[2]
		root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 24
	root.add_child(cam)
	for key: String in Kits.ORDER:
		for team in 2:
			await _shoot(key, team, env.environment, cam)
	quit()


func _shoot(key: String, team: int, env: Environment, cam: Camera3D) -> void:
	var hue: Color = Battle.HUE[key]
	env.background_color = Color(0.10, 0.12, 0.14).lerp(hue, 0.16)
	var f := Figure.make(key, team)
	root.add_child(f)
	if key == "oathwarden":
		f.rest("Idle_Loop")
	var d: Array = FRAME[key]
	f.rotation.y = PI + deg_to_rad(d[2])
	RenderingServer.render_loop_enabled = false
	for i in 40:
		f.stride(Vector2.ZERO, 1 / 30.0)
		await process_frame
	RenderingServer.render_loop_enabled = true
	var head := f.bone_at("Head")
	var tall: float = Figure.SCALE[key]
	cam.look_at_from_position(head + Vector3(0, (d[0] + d[3]) * tall, d[1] * 1.55), head + Vector3(0, d[0] * tall, 0))
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	img.save_png("res://assets/ui/portraits/%s_%d.png" % [key, team])
	f.free()
