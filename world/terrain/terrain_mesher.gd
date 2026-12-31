class_name TerrainMesher
extends RefCounted
## Baut Gelände-Kacheln und die Bergkulisse als Netze.

const SKIRT := 3.0


## Baut eine Kachel. `step` ist die Rasterweite: 1 = fein, 2 = mittel, 4 = grob.
static func build_chunk(field: HeightField, chunk: Vector2i, chunk_cells: int, step: int, surface: Callable) -> ArrayMesh:
	var n := chunk_cells / step
	var row_length := n + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for row in row_length:
		for column in row_length:
			var gx := chunk.x * chunk_cells + column * step
			var gz := chunk.y * chunk_cells + row * step
			var point := Vector3(
				gx * field.cell_size - field.half, field.heights[gz * field.side + gx], gz * field.cell_size - field.half)
			var normal := field.grid_normal(gx, gz)
			vertices.append(point)
			normals.append(normal)
			colors.append(surface.call(point.x, point.z, normal))
	for row in n:
		for column in n:
			var i := row * row_length + column
			indices.append_array([i, i + 1, i + row_length, i + 1, i + row_length + 1, i + row_length])
	# Schürzen verdecken Ritzen zwischen Kacheln verschiedener Feinheit.
	var rim: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for k in row_length:
		rim[0].append(n - k)
		rim[1].append(n * row_length + k)
		rim[2].append(k * row_length)
		rim[3].append((n - k) * row_length + n)
	for edge in rim:
		var base := vertices.size()
		for i in edge:
			vertices.append(vertices[i] + Vector3.DOWN * SKIRT)
			normals.append(normals[i])
			colors.append(colors[i])
		for k in n:
			indices.append_array([edge[k], edge[k + 1], base + k, edge[k + 1], base + k + 1, base + k])
	return _mesh(vertices, normals, colors, indices)


## Berge außerhalb des Spielfelds: Ringe, die am Rand des Rasters beginnen.
static func build_backdrop(shape: CreekShape, inner: float, segments_per_side: int) -> ArrayMesh:
	var scales: Array[float] = [1.0, 1.08, 1.18, 1.3, 1.45, 1.63, 1.85, 2.1, 2.4, 2.75, 3.2, 3.7, 4.3, 5.0, 5.9, 7.0, 8.4]
	var count := segments_per_side * 4
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for ring_scale in scales:
		var d := 3.0 * ring_scale * ring_scale
		for k in count:
			var flat := _square_point(k, segments_per_side) * inner * ring_scale
			var h := shape.height(flat.x, flat.y)
			var normal := Vector3(
				shape.height(flat.x - d, flat.y) - shape.height(flat.x + d, flat.y), 2.0 * d,
				shape.height(flat.x, flat.y - d) - shape.height(flat.x, flat.y + d)).normalized()
			vertices.append(Vector3(flat.x, h, flat.y))
			normals.append(normal)
			colors.append(shape.surface(flat.x, flat.y, normal))
	for ring in scales.size() - 1:
		for k in count:
			var a := ring * count + k
			var b := ring * count + (k + 1) % count
			indices.append_array([a, a + count, b, b, a + count, b + count])
	return _mesh(vertices, normals, colors, indices)


static func _square_point(k: int, per_side: int) -> Vector2:
	var t := 2.0 * (k % per_side) / per_side - 1.0
	match k / per_side:
		0: return Vector2(t, -1.0)
		1: return Vector2(1.0, t)
		2: return Vector2(-t, 1.0)
		_: return Vector2(-1.0, -t)


static func _mesh(
		vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
