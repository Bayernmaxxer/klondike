class_name HeightField
extends RefCounted
## Quadratisches Höhenraster um den Ursprung.

var cells: int
var cell_size: float
var side: int
var half: float
var heights: PackedFloat32Array


func _init(values: PackedFloat32Array, size_of_cell: float) -> void:
	heights = values
	side = roundi(sqrt(values.size()))
	cells = side - 1
	cell_size = size_of_cell
	half = cells * cell_size * 0.5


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


## Kollisionsdaten für einen Ausschnitt um `center` (in Zellen). Höhen in Zellbreiten,
## weil die Form mit einheitlicher Skalierung `cell_size` verwendet werden muss.
func collision_patch(center: Vector2i, half_cells: int) -> PackedFloat32Array:
	var width := half_cells * 2 + 1
	var result := PackedFloat32Array()
	result.resize(width * width)
	var scale := 1.0 / cell_size
	for r in width:
		var row := clampi(center.y - half_cells + r, 0, cells) * side
		for c in width:
			result[r * width + c] = heights[row + clampi(center.x - half_cells + c, 0, cells)] * scale
	return result
