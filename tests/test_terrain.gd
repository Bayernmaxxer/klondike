extends GutTest


func _slope_field() -> HeightField:
	var values := PackedFloat32Array()
	for row in 17:
		for column in 17:
			values.append(0.5 * (column * 2.0 - 16.0) + 0.25 * (row * 2.0 - 16.0))
	return HeightField.new(values, 2.0)


func test_height_field_interpolates_exactly_on_a_plane() -> void:
	var field := _slope_field()
	assert_almost_eq(field.height_at(3.3, -4.7), 0.5 * 3.3 - 0.25 * 4.7, 0.001)
	assert_almost_eq(field.normal_at(0.0, 0.0).x, Vector3(-0.5, 1, -0.25).normalized().x, 0.001)


func test_height_field_clamps_outside() -> void:
	assert_almost_eq(_slope_field().height_at(999.0, 0.0), 0.5 * 16.0, 0.001)


func test_collision_patch_is_centred_and_scaled() -> void:
	var patch := _slope_field().collision_patch(Vector2i(8, 8), 2)
	assert_eq(patch.size(), 25)
	assert_almost_eq(patch[12], 0.0, 0.001)
	assert_almost_eq(patch[13], 0.5, 0.001, "eine Zelle weiter: 1 m hoch, in Zellbreiten 0,5")


func _covered(blocks: Array[ArrayMesh]) -> float:
	var area := 0.0
	for mesh in blocks:
		var arrays := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var i: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in range(0, i.size(), 3):
			var cross := (v[i[t + 1]] - v[i[t]]).cross(v[i[t + 2]] - v[i[t]]).y
			# Godot zeichnet Dreiecke im Uhrzeigersinn als Vorderseite.
			if cross >= 0.0:
				fail_test("Dreieck zeigt nach unten")
			area -= cross * 0.5
	return area


func test_clipmap_blocks_cover_square_and_ring() -> void:
	assert_eq(_covered(Clipmap.build_blocks(16, 0)), 32.0 * 32.0)
	assert_eq(_covered(Clipmap.build_blocks(16, 7)), 32.0 * 32.0 - 14.0 * 14.0)
	assert_eq(Clipmap.build_blocks(16, 7).size(), 12)


func test_rings_never_leave_a_gap() -> void:
	var cells := 64
	for step in 200:
		var focus := Vector3(step * 7.3 - 700.0, 0, step * -3.1)
		for ring in Clipmap.RINGS - 1:
			var inner := Clipmap.snapped_center(focus, ring)
			var outer := Clipmap.snapped_center(focus, ring + 1)
			var reach := Clipmap.BASE_CELL * (1 << ring) * cells
			var hole := Clipmap.BASE_CELL * (2 << ring) * (cells / 2 - 1)
			if maxf(absf(inner.x - outer.x), absf(inner.z - outer.z)) + hole > reach:
				fail_test("Lücke bei Ring %d" % ring)
	pass_test("keine Lücke")
