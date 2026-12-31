class_name HeightField
extends RefCounted
## Quadratisches Höhenraster um den Ursprung.

var cells: int
var cell_size: float
var side: int
var half: float
var heights := PackedFloat32Array()


func _init(cell_count: int, size_of_cell: float) -> void:
	cells = cell_count
	cell_size = size_of_cell
	side = cells + 1
	half = cells * cell_size * 0.5
	heights.resize(side * side)


## Füllt eine Zeile. So lässt sich die Arbeit auf mehrere Bilder verteilen.
func fill_row(row: int, height_function: Callable) -> void:
	var z := row * cell_size - half
	for column in side:
		heights[row * side + column] = height_function.call(column * cell_size - half, z)


func height_at(x: float, z: float) -> float:
	var fx := clampf((x + half) / cell_size, 0.0, cells)
	var fz := clampf((z + half) / cell_size, 0.0, cells)
	var column := mini(int(fx), cells - 1)
	var row := mini(int(fz), cells - 1)
	var tx := fx - column
	var tz := fz - row
	var i := row * side + column
	return lerpf(lerpf(heights[i], heights[i + 1], tx), lerpf(heights[i + side], heights[i + side + 1], tx), tz)


func normal_at(x: float, z: float) -> Vector3:
	var d := cell_size
	return Vector3(
		height_at(x - d, z) - height_at(x + d, z), 2.0 * d, height_at(x, z - d) - height_at(x, z + d)).normalized()


func grid_normal(column: int, row: int) -> Vector3:
	var left := heights[row * side + maxi(column - 1, 0)]
	var right := heights[row * side + mini(column + 1, cells)]
	var up := heights[maxi(row - 1, 0) * side + column]
	var down := heights[mini(row + 1, cells) * side + column]
	return Vector3(left - right, 2.0 * cell_size, up - down).normalized()


## Kollisionsform. Muss mit einheitlicher Skalierung `cell_size` verwendet werden.
func to_collision_shape() -> HeightMapShape3D:
	var shape := HeightMapShape3D.new()
	shape.map_width = side
	shape.map_depth = side
	var scaled := PackedFloat32Array(heights)
	for i in scaled.size():
		scaled[i] /= cell_size
	shape.map_data = scaled
	return shape
