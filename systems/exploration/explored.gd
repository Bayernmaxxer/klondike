class_name Explored
extends RefCounted
## Welche Teile der Region die Figur schon gesehen hat, als Raster.

signal place_found(index: int)

const SIDE := 64
const CELL := RegionData.PLAY_RADIUS * 2.0 / SIDE
const NEAR := 110.0
## Von oben sieht man weiter: Meter je Höhenmeter.
const VIEW_PER_METER := 1.6
const FAR := 420.0

## 0 = unbekannt, 255 = bekannt.
var cells := PackedByteArray()
var places: Array = []
var version := 0


func _init() -> void:
	cells.resize(SIDE * SIDE)


static func sight(height_above_valley: float) -> float:
	return minf(FAR, NEAR + maxf(0.0, height_above_valley) * VIEW_PER_METER)


## Deckt die Umgebung auf. Wahr, wenn etwas Neues dabei war.
func reveal(x: float, z: float, radius: float) -> bool:
	var center := Vector2(x, z) / CELL + Vector2.ONE * SIDE * 0.5
	var reach := radius / CELL
	var changed := false
	for row in range(maxi(0, floori(center.y - reach)), mini(SIDE, ceili(center.y + reach) + 1)):
		for column in range(maxi(0, floori(center.x - reach)), mini(SIDE, ceili(center.x + reach) + 1)):
			var i := row * SIDE + column
			if cells[i] == 0 and Vector2(column + 0.5, row + 0.5).distance_to(center) <= reach:
				cells[i] = 255
				changed = true
	if changed:
		version += 1
	return changed


func knows(x: float, z: float) -> bool:
	var column := floori(x / CELL + SIDE * 0.5)
	var row := floori(z / CELL + SIDE * 0.5)
	return column >= 0 and row >= 0 and column < SIDE and row < SIDE and cells[row * SIDE + column] > 0


func visit(index: int) -> void:
	if not places.has(index):
		places.append(index)
		place_found.emit(index)


func share() -> float:
	return 1.0 - float(cells.count(0)) / cells.size()


func save_state() -> Dictionary:
	var bits := PackedByteArray()
	bits.resize(SIDE * SIDE / 8)
	for i in cells.size():
		if cells[i] > 0:
			bits[i >> 3] |= 1 << (i & 7)
	return {"cells": bits.hex_encode(), "places": places}


func load_state(state: Dictionary) -> void:
	places = (state.get("places", []) as Array).map(func(index: Variant) -> int: return int(index))
	var text := str(state.get("cells", ""))
	if text.length() != SIDE * SIDE / 4 or not text.is_valid_hex_number():
		return
	var bits := text.hex_decode()
	for i in cells.size():
		cells[i] = 255 if bits[i >> 3] & (1 << (i & 7)) else 0
	version += 1
