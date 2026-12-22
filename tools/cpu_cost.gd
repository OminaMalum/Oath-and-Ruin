extends SceneTree
## How long a frame of game code takes, with drawing switched off:
## godot --headless --path . -s tools/cpu_cost.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.begin_match("oathwarden", 2, 5, true, 90.0)
	Engine.max_fps = 0
	for i in 60:
		await process_frame
	for part: String in ["everything", "without views", "without figures' cloth"]:
		var t := Time.get_ticks_usec()
		var sim := 0.0
		for i in 240:
			await process_frame
			sim += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		print("%-24s %.2f ms a frame, %d units" % [part, (Time.get_ticks_usec() - t) / 240000.0, main.battle.world.units.size()])
		if part == "everything":
			main.battle.set_process(false)
		else:
			for v: UnitView in main.battle.views.values():
				if v.figure and v.figure._cloth:
					v.figure._cloth.active = false
	quit()
