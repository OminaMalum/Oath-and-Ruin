extends SceneTree
## Bakes the plain body each figure casts its shadow with: every material in one
## surface, far fewer triangles. A figure's shadow is drawn up to four times a
## frame, so this is most of what a crowd costs. Run after figures.py:
##   godot --headless --path . -s tools/shades.gd

const KEEP := 0.14  ## Share of the triangles a shadow needs.


func _init() -> void:
	for name: String in Figure.SCALE:
		var fig: Node = (load("res://assets/figures/%s.glb" % name) as PackedScene).instantiate()
		var set := {}
		for m: MeshInstance3D in fig.find_children("*", "MeshInstance3D", true, false):
			set[String(m.name)] = _plain(m.mesh)
			print(name, " ", m.name, " ", set[String(m.name)].surface_get_array_index_len(0) / 3)
		var shade := ShadeSet.new()
		shade.bodies = set
		ResourceSaver.save(shade, "res://assets/figures/%s.shade.res" % name, ResourceSaver.FLAG_COMPRESS)
		fig.free()
	quit()


func _plain(from: Mesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in from.get_surface_count():
		var a := from.surface_get_arrays(s)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] else PackedInt32Array()
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] else PackedFloat32Array()
		@warning_ignore("integer_division")
		var per := bones.size() / at.size()
		if per == 8:
			st.set_skin_weight_count(SurfaceTool.SKIN_8_WEIGHTS)
		for i: int in a[Mesh.ARRAY_INDEX]:
			if per:
				st.set_bones(bones.slice(i * per, i * per + per))
				st.set_weights(weights.slice(i * per, i * per + per))
			st.add_vertex(at[i])
	st.index()
	var whole := st.commit_to_arrays()
	var many: int = whole[Mesh.ARRAY_INDEX].size()
	var slim := ImporterMesh.new()
	slim.add_surface(Mesh.PRIMITIVE_TRIANGLES, whole, [], {}, null, "", Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if whole[Mesh.ARRAY_BONES] and whole[Mesh.ARRAY_BONES].size() / whole[Mesh.ARRAY_VERTEX].size() == 8 else 0)
	slim.generate_lods(180.0, 0.0, [])
	for i in slim.get_surface_lod_count(0):
		var fewer := slim.get_surface_lod_indices(0, i)
		if fewer.size() >= many * KEEP * 0.6:
			whole[Mesh.ARRAY_INDEX] = fewer
	# Drop the points nothing uses any more.
	var tidy := SurfaceTool.new()
	tidy.create_from_arrays(whole)
	tidy.deindex()
	tidy.index()
	return tidy.commit()
