extends SceneTree
## What a frame of game code costs, part by part, with drawing switched off:
## godot --headless --path . -s tools/cpu_cost.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.begin_match("oathwarden", 2, 5, true, 90.0)
	for i in 60:
		await process_frame
	var b := main.battle
	paused = true
	_time("rules, one tick", func() -> void: b.world.step())
	_time("battle and camera", func() -> void: b._process(1.0 / 60.0))
	_time("units", func() -> void:
		for v: UnitView in b.views.values():
			v.tick(0.5, 1.0 / 60.0))
	_time("figures", func() -> void:
		for v: UnitView in b.views.values():
			if v.figure:
				v.figure._tree.advance(1.0 / 60.0))
	print("%d units, %d nodes" % [b.world.units.size(), get_node_count()])
	quit()


func _time(what: String, act: Callable) -> void:
	var all: Array[float] = []
	for i in 200:
		var t := Time.get_ticks_usec()
		act.call()
		all.append((Time.get_ticks_usec() - t) / 1000.0)
	all.sort()
	print("%-20s %.2f ms, one in twenty over %.2f" % [what, all[100], all[190]])
