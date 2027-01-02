class_name VitalsView
extends Control
## Drei kleine Balken für Wärme, Sättigung und Gesundheit.

const BARS := [
	["Wärme", Color(0.92, 0.52, 0.22)], ["Sättigung", Color(0.66, 0.70, 0.34)], ["Gesundheit", Color(0.78, 0.26, 0.22)]]

var vitals: Vitals

var _time := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(236, 84)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if vitals == null:
		return
	var font := get_theme_default_font()
	var values: Array[float] = [vitals.warmth, vitals.food, vitals.health]
	for i in 3:
		var y := i * 28.0
		var low := values[i] < Vitals.LOW
		var alpha := 0.65 + 0.35 * sin(_time * 5.0) if low else 0.95
		draw_string_outline(font, Vector2(0, y + 16), BARS[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color(0, 0, 0, 0.75))
		draw_string(font, Vector2(0, y + 16), BARS[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.92, 0.87))
		var bar := Rect2(94, y + 6, 116, 9)
		draw_rect(bar.grow(2), Color(0.05, 0.05, 0.05, 0.7))
		if i == 2 and vitals.healing > Vitals.MEND and vitals.health < 99.5:
			# Am Feuer leuchtet der Balken und ein Plus zeigt: Hier wird es besser.
			var glow := 0.55 + 0.45 * sin(_time * 4.0)
			draw_rect(bar.grow(4), Color(1.0, 0.72, 0.35, 0.45 * glow))
			draw_string_outline(font, Vector2(218, y + 17), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.75))
			draw_string(font, Vector2(218, y + 17), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.82, 0.5, 0.6 + 0.4 * glow))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * values[i] / 100.0, bar.size.y)), Color(BARS[i][1], alpha))
