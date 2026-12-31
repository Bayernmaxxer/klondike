class_name GameWindow
extends CenterContainer
## Grundgerüst für Fenster im Spiel: Überschrift, Inhalt, Schließen.

signal closed

var content := VBoxContainer.new()

var _title := Label.new()
var _box := VBoxContainer.new()
var _scroll := ScrollContainer.new()


func _init(title: String, width := 640.0) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	add_child(panel)
	_box.custom_minimum_size.x = width
	_box.add_theme_constant_override("separation", 14)
	panel.add_child(_box)
	var head := HBoxContainer.new()
	_box.add_child(head)
	_title.text = title
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_size_override("font_size", 28)
	_title.add_theme_color_override("font_color", Color(0.88, 0.66, 0.23))
	head.add_child(_title)
	head.add_child(button("Schließen", close))
	content.add_theme_constant_override("separation", 8)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	_box.add_child(_scroll)
	content.minimum_size_changed.connect(_fit)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") or event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		close()


## So hoch wie der Inhalt, aber nie höher als der Bildschirm.
func _fit() -> void:
	var room := (get_viewport_rect().size.y if is_inside_tree() else 720.0) - 170.0
	_scroll.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, room)


func _ready() -> void:
	_fit()


func close() -> void:
	closed.emit()
	queue_free()


func clear() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()


static func button(text: String, action: Callable, enabled := true) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.disabled = not enabled
	made.pressed.connect(action)
	return made


static func text_line(text: String, font_size := 18, faded := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if faded:
		label.modulate.a = 0.7
	return label


## Zeile mit Name, Beschreibung und Knöpfen rechts.
func add_row(title: String, note: String, buttons: Array) -> void:
	var row := PanelContainer.new()
	row.theme_type_variation = &"Row"
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(text_line(title))
	if not note.is_empty():
		words.add_child(text_line(note, 16, true))
	line.add_child(words)
	for item: Button in buttons:
		item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(item)
	content.add_child(row)
