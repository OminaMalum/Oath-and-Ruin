extends SceneTree
## The dead must stay down however slowly the frames come:
## godot --headless --path . --fixed-fps 30 -s tools/fall_check.gd

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var bad := 0
	for key in Kits.ORDER:
		var f := Figure.make(key, 0)
		root.add_child(f)
		for i in 20:
			await process_frame
		f.die()
		for i in 600:
			await process_frame
			var head := f.skeleton.global_transform * f.skeleton.get_bone_global_pose(f.skeleton.find_bone("Head"))
			if i > 150 and head.origin.y > 0.4:
				bad += 1
				print("FAILED  %s stands up again after %d frames" % [key, i])
				break
		f.free()
	print("%d of %d stay down" % [Kits.ORDER.size() - bad, Kits.ORDER.size()])
	quit(1 if bad else 0)
