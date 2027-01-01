class_name FishMeter
extends Control
## Zeigt beim Drillen die Spannung der Schnur und wie nah der Fisch ist.

const CALM := Color(0.42, 0.62, 0.32)
const WARN := Color(0.50, 0.17, 0.12)

var run: FishRun


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if run == null or run.phase != FishRun.FIGHT:
		return
	var font := get_theme_default_font()
	var bar := Rect2(0, 22, size.x, 20)
	draw_rect(bar.grow(3), Color(0.05, 0.05, 0.05, 0.75))
	draw_rect(bar, Color(0.24, 0.22, 0.20))
	draw_rect(Rect2(size.x * 0.06, bar.position.y, size.x * 0.72, bar.size.y), CALM)
	draw_rect(Rect2(size.x * 0.78, bar.position.y, size.x * 0.22, bar.size.y), WARN)
	draw_rect(Rect2(run.tension * size.x - 3, bar.position.y - 7, 6, bar.size.y + 14), Color(0.98, 0.95, 0.88))
	for entry: Array in [["locker", HORIZONTAL_ALIGNMENT_LEFT], ["reißt", HORIZONTAL_ALIGNMENT_RIGHT]]:
		draw_string_outline(font, Vector2(0, 14), entry[0], entry[1], size.x, 16, 5, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(0, 14), entry[0], entry[1], size.x, 16)
	var rest := Rect2(0, 58, size.x, 8)
	draw_rect(rest.grow(2), Color(0.05, 0.05, 0.05, 0.75))
	draw_rect(Rect2(rest.position, Vector2(size.x * (1.0 - run.distance), rest.size.y)), Color(0.55, 0.70, 0.78))
