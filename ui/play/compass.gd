class_name Compass
extends Control
## Kompassband oben im Bild: Himmelsrichtungen zur Blickrichtung und ein roter Punkt für das Ziel des Auftrags.

const NAMES: Array[String] = ["N", "NO", "O", "SO", "S", "SW", "W", "NW"]
## So viel der Runde ist sichtbar.
const VIEW := deg_to_rad(150.0)

var bearing := 0.0
var goal := NAN


func point(new_bearing: float, new_goal: float) -> void:
	if is_equal_approx(bearing, new_bearing) and (goal == new_goal or (is_nan(goal) and is_nan(new_goal))):
		return
	bearing = new_bearing
	goal = new_goal
	queue_redraw()


## Himmelsrichtung, in die gerade geschaut wird.
func facing() -> String:
	return NAMES[posmod(roundi(bearing / (PI / 4.0)), 8)]


func _place(angle: float) -> float:
	return size.x * (0.5 + wrapf(angle - bearing, -PI, PI) / VIEW)


func _draw() -> void:
	var font := get_theme_default_font()
	for i in 24:
		var x := _place(i * TAU / 24.0)
		var fade := 1.0 - smoothstep(0.34, 0.5, absf(x / size.x - 0.5))
		if fade <= 0.0:
			continue
		if i % 3 == 0:
			var big := i % 6 == 0
			var height := 23 if big else 15
			var color := Color(1.0, 0.72, 0.42, fade) if i == 0 else Color(0.97, 0.94, 0.86, fade * (1.0 if big else 0.8))
			draw_string_outline(font, Vector2(x - 20, 22), NAMES[i / 3], HORIZONTAL_ALIGNMENT_CENTER, 40, height, 6, Color(0, 0, 0, 0.75 * fade))
			draw_string(font, Vector2(x - 20, 22), NAMES[i / 3], HORIZONTAL_ALIGNMENT_CENTER, 40, height, color)
		else:
			draw_line(Vector2(x, 11), Vector2(x, 20), Color(0, 0, 0, 0.55 * fade), 4.0)
			draw_line(Vector2(x, 12), Vector2(x, 19), Color(0.97, 0.94, 0.86, 0.7 * fade), 1.6)
	if not is_nan(goal):
		var at := Vector2(clampf(_place(goal), 8.0, size.x - 8.0), 37)
		draw_circle(at, 6.0, Color(0, 0, 0, 0.6))
		draw_circle(at, 4.2, Color(0.86, 0.22, 0.14))
	var middle := size.x * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(middle - 6, 1), Vector2(middle + 6, 1), Vector2(middle, 8)]), Color(0.97, 0.94, 0.86))
