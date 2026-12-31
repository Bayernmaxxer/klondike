class_name TalkWindow
extends Control
## Gespräch am unteren Bildrand mit Antworten zum Anklicken oder über die Zifferntasten.

signal closed

const LETTERS_PER_SECOND := 55.0

var _resource: DialogueResource
var _talk: Talk
var _speaker := ""
var _name := Label.new()
var _text := Label.new()
var _answers := GridContainer.new()
var _next := ""
var _responses: Array[DialogueResponse] = []
var _shown := 0.0
var _busy := false
var _notice := Label.new()


func _init(resource: DialogueResource, talk: Talk, speaker: String) -> void:
	_resource = resource
	_talk = talk
	_speaker = speaker
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -18.0
	panel.offset_top = -18.0
	add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(1000, 0)
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_name.add_theme_font_size_override("font_size", 22)
	_name.add_theme_color_override("font_color", Color(0.88, 0.66, 0.23))
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_name)
	_notice.add_theme_color_override("font_color", Color(0.70, 0.82, 0.50))
	head.add_child(_notice)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 20)
	_text.custom_minimum_size.y = 56
	box.add_child(_text)
	_answers.add_theme_constant_override("h_separation", 6)
	_answers.add_theme_constant_override("v_separation", 4)
	box.add_child(_answers)


func _ready() -> void:
	_talk.notice = func(text: String) -> void: _notice.text = text
	_go("start")


func close() -> void:
	_talk.notice = Callable()
	closed.emit()
	queue_free()


func _process(delta: float) -> void:
	_shown += delta * LETTERS_PER_SECOND
	_text.visible_characters = mini(int(_shown), _text.text.length())
	_answers.modulate.a = 1.0 if _is_written() else 0.0


func _is_written() -> bool:
	return _shown >= _text.text.length()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_continue()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_action("menu"):
		close()
	elif event.is_action("use") or event.is_action("ui_accept"):
		_continue()
	else:
		var number: int = event.keycode - KEY_1
		if number >= 0 and number < _responses.size() and _is_written():
			_choose(number)


func _continue() -> void:
	if not _is_written():
		_shown = 10000.0
	elif _responses.is_empty():
		_go(_next)


func _choose(index: int) -> void:
	_go(_responses[index].next_id)


func _go(key: String) -> void:
	if _busy:
		return
	_busy = true
	_notice.text = ""
	var line: DialogueLine = await DialogueManager.get_next_dialogue_line(_resource, key, [{"talk": _talk}])
	_busy = false
	if not is_inside_tree():
		return
	if line == null:
		close()
		return
	# Zeilen ohne Sprecher sind reine Auswahlen: der letzte Satz bleibt stehen.
	if line.text:
		_name.text = _speaker
		_text.text = line.text
		_shown = 0.0
	_next = line.next_id
	_responses.assign(line.responses.filter(func(response: DialogueResponse) -> bool: return response.is_allowed))
	for child in _answers.get_children():
		_answers.remove_child(child)
		child.queue_free()
	_answers.columns = 2 if _responses.size() > 2 else 1
	for i in _responses.size():
		_answers.add_child(_answer("%d.  %s" % [i + 1, _responses[i].text], _choose.bind(i)))
	if _responses.is_empty():
		_answers.add_child(_answer("Weiter", _continue))


func _answer(text: String, action: Callable) -> Button:
	var made := GameWindow.button(text, action)
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made
