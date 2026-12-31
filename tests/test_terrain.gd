extends GutTest


func _slope_field() -> HeightField:
	var field := HeightField.new(16, 2.0)
	for row in field.side:
		field.fill_row(row, func(x: float, z: float) -> float: return 0.5 * x + 0.25 * z)
	return field


func test_height_field_interpolates_exactly_on_a_plane() -> void:
	var field := _slope_field()
	assert_almost_eq(field.height_at(3.3, -4.7), 0.5 * 3.3 - 0.25 * 4.7, 0.001)
	assert_almost_eq(field.normal_at(0.0, 0.0).x, Vector3(-0.5, 1, -0.25).normalized().x, 0.001)


func test_height_field_clamps_outside() -> void:
	var field := _slope_field()
	assert_almost_eq(field.height_at(999.0, 0.0), 0.5 * 16.0, 0.001)


func test_chunk_mesh_has_expected_triangles_and_covers_area() -> void:
	var field := _slope_field()
	var plain := func(_x: float, _z: float, _n: Vector3) -> Color: return Color.BLACK
	var mesh := TerrainMesher.build_chunk(field, Vector2i.ZERO, 8, 1, plain)
	var arrays := mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	assert_eq(indices.size() / 3, 8 * 8 * 2 + 4 * 8 * 2)
	assert_almost_eq(mesh.get_aabb().size.x, 16.0, 0.01)


func test_chunk_triangles_face_up() -> void:
	var field := _slope_field()
	var plain := func(_x: float, _z: float, _n: Vector3) -> Color: return Color.BLACK
	var arrays := TerrainMesher.build_chunk(field, Vector2i.ZERO, 8, 2, plain).surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var i: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Godot zeichnet Dreiecke im Uhrzeigersinn als Vorderseite.
	assert_lt((v[i[1]] - v[i[0]]).cross(v[i[2]] - v[i[0]]).y, 0.0)
