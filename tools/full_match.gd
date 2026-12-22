extends SceneTree
## Plays whole matches through the real game, effects and screen included, and
## reports anything left behind: godot --headless --path . --fixed-fps 30 -s tools/full_match.gd -- SEED CHAMPION

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.begin_match(args[1], 2, int(args[0]), true)
	var b := main.battle
	var ended := [false]
	b.finished.connect(func(_won: bool) -> void: ended[0] = true)
	var next := 60.0
	while not ended[0]:
		await process_frame
		if b.world.time > next:
			next += 180.0
			print("%5d s  %d nodes  %d effects  %d MB" % [int(b.world.time), get_node_count(), b.fx.get_child_count(), OS.get_static_memory_usage() / 1048576])
	await process_frame
	print("finished at %d s, results open: %s, speed %.2f" % [int(b.world.time), main._page.get_child_count() > 1, Engine.time_scale])
	main.open_menu()
	for i in 10:
		await process_frame
	print("menu again, %d nodes" % get_node_count())
	quit()
