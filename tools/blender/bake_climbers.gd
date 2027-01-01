extends SceneTree
## Friert die Figur in zwei Schritten eines steilen Aufstiegs ein, als Vorlage für make_climbers.py.
## Aufruf (braucht Grafik): godot --path . -s tools/blender/bake_climbers.gd -- <ziel.json>


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var model: Node3D = load("res://actors/player/player_model.gd").new()
	model.kind = "man_heavy"
	model.look = {"head": "hat", "wear_coat": true, "wear_scarf": true, "mittens": true, "beard": 0.8}
	root.add_child(model)
	await process_frame
	var result := []
	for phase: float in [0.04, 0.54]:
		model._phase = phase
		model._speed = 1.25
		for key: String in model._pose:
			model._pose[key] = 1.0 if key == "hold" else model.POSES["load"].get(key, 0.0)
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
		result.append(parts)
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_string(JSON.stringify(result))
	out.close()
	quit()
