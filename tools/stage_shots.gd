extends SceneTree
## Photographs the arena from a player's eye. Needs a display:
## godot --path . --rendering-driver opengl3 -s tools/stage_shots.gd -- outdir [names]

const VIEWS := {
	"base": [Vector3(0.8, 2.5, 80), Vector3(0, 1.6, 60)],
	"lane": [Vector3(1.5, 2.6, 40), Vector3(-1, 1.4, 20)],
	"mid": [Vector3(-3, 2.6, 12), Vector3(6, 1.6, 0)],
	"court": [Vector3(19, 2.6, 8), Vector3(32, 2.0, -3)],
	"font": [Vector3(-17, 2.6, -7), Vector3(-29, 1.5, 2)],
	"flank": [Vector3(-20, 2.6, 38), Vector3(-20, 1.6, 18)],
	"west": [Vector3(-20, 4.0, 40), Vector3(-26, 4.0, 10)],
	"west_far": [Vector3(-20, 4.0, -40), Vector3(-26, 4.0, -10)],
	"east": [Vector3(20, 4.0, 8), Vector3(26, 5.0, 25)],
	"east_far": [Vector3(20, 4.0, -8), Vector3(26, 5.0, -25)],
	"top": [Vector3(-70, 95, 70), Vector3(0, 0, 0)],
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Settings.graphics = 1
	var t := Time.get_ticks_msec()
	var stage := Stage.new()
	root.add_child(stage)
	print("built in ", Time.get_ticks_msec() - t)
	root.size = Vector2i(960, 540)
	var cam := Camera3D.new()
	cam.fov = 62
	cam.far = 400
	root.add_child(cam)
	for v: String in VIEWS:
		if args.size() > 1 and v not in args:
			continue
		cam.look_at_from_position(VIEWS[v][0], VIEWS[v][1])
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args[0], v], 0.9)
		print(v, " ", Time.get_ticks_msec() - t, " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
