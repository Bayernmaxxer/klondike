class_name PlayHud
extends Control
## Anzeigen beim Spielen: Geld und Gold, mögliche Handlungen, Meldungen und die Pfanne.

var _purse := Label.new()
var _prompt := VBoxContainer.new()
var _note := Label.new()
var _lines: Array[Label] = []
var _message := Label.new()
var _message_fade: Tween
var _meter := PanMeter.new()
var _fish_meter := FishMeter.new()
var _pan_text := Label.new()
var _compass := Compass.new()
var _day := Label.new()
var _quest := Label.new()
var _vitals := VitalsView.new()
var _frost := ColorRect.new()
var _frost_material := ShaderMaterial.new()
var _curtain := ColorRect.new()
var _wound := ColorRect.new()
var _sight := Control.new()
var _reload := 0.0
var _rounds := 0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost_material.shader = preload("res://ui/play/frost.gdshader")
	_frost_material.set_shader_parameter("detail", preload("res://assets/nature/snow_n.png"))
	_frost.material = _frost_material
	_place(_frost, Vector4(0, 0, 1, 1), Rect2())
	_style(_purse, 22)
	_purse.add_theme_color_override("font_color", Color(0.97, 0.80, 0.42))
	_purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_purse, Vector4(1, 0, 1, 0), Rect2(-560, 24, 420, 34))
	_place(_prompt, Vector4(0, 1, 1, 1), Rect2(0, -190, 0, 150))
	_prompt.alignment = BoxContainer.ALIGNMENT_END
	_style(_note, 18)
	_note.modulate = Color(1, 1, 1, 0.85)
	_prompt.add_child(_note)
	for i in 3:
		var line := Label.new()
		_style(line, 22)
		_lines.append(line)
		_prompt.add_child(line)
	_place(_compass, Vector4(0.5, 0, 0.5, 0), Rect2(-190, 10, 380, 44))
	_style(_day, 18)
	_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_day, Vector4(1, 0, 1, 0), Rect2(-560, 56, 420, 28))
	_style(_quest, 17)
	_quest.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_quest.modulate = Color(1.0, 0.93, 0.78)
	_place(_quest, Vector4(1, 0, 1, 0), Rect2(-760, 88, 740, 52))
	_place(_vitals, Vector4(0, 1, 0, 1), Rect2(22, -104, 210, 84))
	_style(_message, 24)
	_message.modulate.a = 0.0
	_place(_message, Vector4(0, 0.22, 1, 0.22), Rect2(0, 0, 0, 40))
	_place(_meter, Vector4(0.5, 1, 0.5, 1), Rect2(-220, -170, 440, 74))
	_place(_fish_meter, Vector4(0.5, 1, 0.5, 1), Rect2(-220, -170, 440, 74))
	_fish_meter.hide()
	_style(_pan_text, 20)
	_place(_pan_text, Vector4(0, 1, 1, 1), Rect2(0, -84, 0, 60))
	_meter.hide()
	_pan_text.hide()
	_wound.color = Color(0.45, 0.02, 0.0, 0.0)
	_place(_wound, Vector4(0, 0, 1, 1), Rect2())
	_place(_sight, Vector4(0.5, 0.5, 0.5, 0.5), Rect2(-60, -60, 120, 120))
	_sight.draw.connect(_draw_sight)
	_sight.hide()
	_curtain.color = Color(0, 0, 0, 0)
	_place(_curtain, Vector4(0, 0, 1, 1), Rect2())
	_curtain.z_index = 5


func show_purse(state: GameState) -> void:
	_purse.text = "%s   ·   %s Gold" % [Market.money(state.cents), Market.weight(state.gold)]


## Blickrichtung und Ziel des Auftrags (NAN = keines), im Bogenmaß von Norden aus im Uhrzeigersinn.
func show_compass(bearing: float, goal: float) -> void:
	_compass.point(bearing, goal)


func show_day(text: String) -> void:
	_day.text = text


func show_quest(text: String) -> void:
	_quest.text = text


func show_vitals(vitals: Vitals) -> void:
	_vitals.vitals = vitals
	_frost_material.set_shader_parameter("amount", smoothstep(38.0, 6.0, vitals.warmth))


## Blendet ins Schwarze, führt `middle` aus und blendet wieder auf.
func fade_through(middle: Callable) -> void:
	var fade := create_tween()
	fade.tween_property(_curtain, "color:a", 1.0, 0.7)
	fade.tween_callback(middle)
	fade.tween_interval(0.5)
	fade.tween_property(_curtain, "color:a", 0.0, 1.0)


## Handlungen in Reichweite. Die erste liegt auf E, die zweite auf F.
func show_options(options: Array[Dictionary]) -> void:
	_note.text = ""
	for i in _lines.size():
		_lines[i].visible = i < options.size()
		if i < options.size():
			_lines[i].text = "[%s]  %s" % [["E", "F", "G"][i], options[i]["text"]]
			_lines[i].modulate.a = 1.0 if options[i].get("enabled", true) else 0.5
			if _note.text.is_empty():
				_note.text = options[i].get("note", "")
	_note.visible = not _note.text.is_empty()


## Fadenkreuz mit Nachladering und Patronenzahl. Negativ = nicht zielen.
func show_sight(reload: float, rounds: int) -> void:
	_sight.visible = reload >= 0.0
	if _sight.visible and (reload != _reload or rounds != _rounds):
		_sight.queue_redraw()
	_reload = reload
	_rounds = rounds


func _draw_sight() -> void:
	var middle := Vector2(60, 60)
	var color := Color(1, 1, 1, 0.9 if _reload <= 0.0 else 0.35)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_sight.draw_line(middle + way * 6.0, middle + way * 13.0, Color(0, 0, 0, 0.5), 4.0)
		_sight.draw_line(middle + way * 6.0, middle + way * 13.0, color, 2.0)
	if _reload > 0.0:
		_sight.draw_arc(middle, 20.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - _reload), 32, Color(1, 1, 1, 0.8), 2.5, true)
	_sight.draw_string(get_theme_default_font(), middle + Vector2(20, 34), str(_rounds), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color)


## Kurz rot, wenn die Figur verletzt wird.
func flash_wound() -> void:
	_wound.color.a = 0.45
	create_tween().tween_property(_wound, "color:a", 0.0, 0.9)


## Macht Platz, solange ein großer Titel an dieser Stelle steht.
func make_room(titled: bool) -> void:
	var high := 0.40 if titled else 0.22
	if _message.anchor_top != high:
		_message.anchor_top = high
		_message.anchor_bottom = high


func say(text: String) -> void:
	_message.text = text
	if _message_fade:
		_message_fade.kill()
	_message.modulate.a = 1.0
	_message_fade = create_tween()
	_message_fade.tween_interval(2.5 + text.length() * 0.035)
	_message_fade.tween_property(_message, "modulate:a", 0.0, 0.8)


func show_pan(run: PanRun) -> void:
	_meter.run = run
	_meter.visible = run != null
	_pan_text.visible = run != null
	_prompt.visible = run == null


func show_fish(run: FishRun) -> void:
	_fish_meter.run = run
	_fish_meter.visible = run != null
	_pan_text.visible = run != null
	_prompt.visible = run == null


func set_pan_text(text: String) -> void:
	_pan_text.text = text


func _style(label: Label, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("outline_size", 7)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _place(control: Control, anchors: Vector4, area: Rect2) -> void:
	control.anchor_left = anchors.x
	control.anchor_top = anchors.y
	control.anchor_right = anchors.z
	control.anchor_bottom = anchors.w
	control.offset_left = area.position.x
	control.offset_top = area.position.y
	control.offset_right = area.position.x + area.size.x
	control.offset_bottom = area.position.y + area.size.y
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
