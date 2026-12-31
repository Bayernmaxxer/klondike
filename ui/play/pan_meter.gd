class_name PanMeter
extends Control
## Zeigt beim Schwenken das Tempo mit gutem Bereich und den Rest an Sand.

const TOP_SPEED := 3.0
const GOOD := Color(0.42, 0.62, 0.32)
const GOLD := Color(0.93, 0.70, 0.27)

var run: PanRun


func _init() -> void:
	custom_minimum_size = Vector2(440, 74)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if run == null:
		return
	var font := get_theme_default_font()
	var bar := Rect2(0, 22, size.x, 20)
	draw_rect(bar.grow(3), Color(0.05, 0.05, 0.05, 0.75))
	draw_rect(bar, Color(0.24, 0.22, 0.20))
	var from := _at(PanRun.SLOWEST)
	var to := _at(run.fastest())
	draw_rect(Rect2(to, bar.position.y, size.x - to, bar.size.y), Color(0.50, 0.17, 0.12))
	draw_rect(Rect2(from, bar.position.y, to - from, bar.size.y), GOOD)
	var x := _at(run.speed)
	draw_rect(Rect2(x - 3, bar.position.y - 7, 6, bar.size.y + 14), Color(0.98, 0.95, 0.88))
	draw_string_outline(font, Vector2(0, 14), "zu langsam", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(0, 14), "zu langsam", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	draw_string_outline(font, Vector2(0, 14), "spült Gold weg", HORIZONTAL_ALIGNMENT_RIGHT, size.x, 16, 5, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(0, 14), "spült Gold weg", HORIZONTAL_ALIGNMENT_RIGHT, size.x, 16)
	var rest := Rect2(0, 58, size.x, 8)
	draw_rect(rest.grow(2), Color(0.05, 0.05, 0.05, 0.75))
	draw_rect(Rect2(rest.position, Vector2(size.x * (1.0 - run.sand), rest.size.y)), GOLD)


func _at(speed: float) -> float:
	return clampf(speed / TOP_SPEED, 0.0, 1.0) * size.x
