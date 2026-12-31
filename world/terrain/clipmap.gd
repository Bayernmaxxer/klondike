class_name Clipmap
extends Node3D
## Gelände-Netz, das der Kamera folgt: innen feine Zellen, jeder Ring nach außen doppelt so grob.
## Die Höhen setzt der Shader, deshalb muss beim Laufen nichts neu gebaut werden.

const RINGS := 6
const BASE_CELL := 2.0

var half_cells := 0

var _rings: Array[Node3D] = []
var _material: Material


func setup(material: Material) -> void:
	_material = material


## `cells` ist die halbe Kantenlänge eines Rings in Zellen, durch vier teilbar.
func rebuild(cells: int) -> void:
	if cells == half_cells:
		return
	half_cells = cells
	for ring in _rings:
		ring.queue_free()
	_rings.clear()
	var full := build_blocks(cells, 0)
	# Ein Rand von einer Zelle Überlappung schließt die Lücke, wenn Ringe verschieden einrasten.
	var hollow := build_blocks(cells, cells / 2 - 1)
	for i in RINGS:
		var ring := Node3D.new()
		ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		ring.scale = Vector3.ONE * BASE_CELL * (1 << i)
		for mesh in (full if i == 0 else hollow):
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.material_override = _material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var box := mesh.get_aabb().grow(2.0)
			box.position.y = -100.0 / ring.scale.y
			box.size.y = 1700.0 / ring.scale.y
			node.custom_aabb = box
			ring.add_child(node)
		add_child(ring)
		_rings.append(ring)


func update_focus(focus: Vector3) -> void:
	for i in _rings.size():
		_rings[i].position = snapped_center(focus, i)


## Jeder Ring rastet auf dem Gitter des nächstgröberen ein.
static func snapped_center(focus: Vector3, ring: int) -> Vector3:
	var grid := BASE_CELL * (2 << ring)
	return Vector3(snappedf(focus.x, grid), 0.0, snappedf(focus.z, grid))


## Quadrat mit Zellen der Größe 1, zerlegt in Blöcke, die einzeln ausgeblendet werden können.
static func build_blocks(cells: int, hole: int) -> Array[ArrayMesh]:
	var tiles := {}
	var block := cells / 2
	for row in range(-cells, cells):
		for column in range(-cells, cells):
			var edge := maxf(absf(column + 0.5), absf(row + 0.5))
			if edge < hole:
				continue
			var bx := floori(float(column) / block)
			var bz := floori(float(row) / block)
			if hole > 0 and bx in [-1, 0] and bz in [-1, 0]:
				# Schmaler Rest am Loch: dem Nachbarblock außen zuschlagen.
				if absf(column + 0.5) > absf(row + 0.5):
					bx = -2 if column < 0 else 1
				else:
					bz = -2 if row < 0 else 1
			var key := Vector2i(bx, bz)
			if not tiles.has(key):
				tiles[key] = [PackedVector3Array(), PackedInt32Array(), {}]
			var tile: Array = tiles[key]
			var ids := PackedInt32Array()
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var point := Vector2i(column, row) + corner
				if not tile[2].has(point):
					tile[2][point] = tile[0].size()
					tile[0].append(Vector3(point.x, 0, point.y))
				ids.append(tile[2][point])
			tile[1].append_array([ids[0], ids[1], ids[2], ids[1], ids[3], ids[2]])
	var result: Array[ArrayMesh] = []
	for tile: Array in tiles.values():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = tile[0]
		arrays[Mesh.ARRAY_INDEX] = tile[1]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.append(mesh)
	return result
