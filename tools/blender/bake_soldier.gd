extends SceneTree
## Friert die Figur stehend, aufrecht ein, als Vorlage für make_soldier.py. Gehen lässt sie später der Shader.
## Aufruf (braucht Grafik): godot --path . -s tools/blender/bake_soldier.gd -- <ziel.json>


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var model: Node3D = load("res://actors/player/player_model.gd").new()
	model.kind = "man_old"
	model.look = {"head": "hat", "wear_coat": true, "mittens": true, "beard": 0.2}
	root.add_child(model)
	await process_frame
	for key: String in model._pose:
		model._pose[key] = 1.0 if key == "hold" else 0.0
	# Arme am Körper, Ellbogen fast gestreckt.
	model._pose["elbow"] = 0.25
	model._apply()
	await process_frame
	var parts := {}
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree() or part.name in ["Eyes", "Buttons"]:
			continue
		var baked := part.bake_mesh_from_current_skeleton_pose()
		var points := []
		var faces := []
		for surface in baked.get_surface_count():
			var arrays := baked.surface_get_arrays(surface)
			var base := points.size()
			for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
				var at := part.global_transform * point
				points.append([at.x, at.y, at.z])
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				faces.append(base + index)
		parts[part.name] = {"points": points, "faces": faces}
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_string(JSON.stringify(parts))
	out.close()
	quit()
