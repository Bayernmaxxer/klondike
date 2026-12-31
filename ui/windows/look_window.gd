class_name LookWindow
extends GameWindow
## Neue Figur: Name, Herkunft und Aussehen mit Vorschau.

signal ready_to_play(name: String, origin: String, look: Dictionary)

const CHOICES := {
	"hair": ["Haare", ["2a1c13", "5c3b22", "8a5a2e", "c29a5b", "8f3f1c", "15110f"]],
	"vest": ["Weste", ["7d6a58", "5d6a7c", "8a5238", "66754f", "7c3a36", "3e3b42"]],
	"shirt": ["Hemd", ["ccc4b3", "f2ede0", "9fb0c0", "b88a7a", "a8a27c", "8c8c94"]],
	"trousers": ["Hose", ["7f8894", "9a8468", "6a6a70", "75583f", "5c6a55", "42424c"]],
	"hat": ["Hut", ["4d4035", "2a2522", "7a6248", "4a4a52", "5a3a2a", "8a7f6e"]],
}
const BEARDS := {"Kein Bart": 0.0, "Stoppeln": 0.45, "Vollbart": 0.95}
const HEADS := {"Hut": "hat", "Mütze": "cap"}

var look := {"hair": "5c3b22", "beard": 0.45, "head": "hat"}

var _name := LineEdit.new()
var _origin := OptionButton.new()
var _model := PlayerModel.new()
var _camera := Camera3D.new()
var _turn := 0.35


func _init() -> void:
	super("Wer bist du?", 860.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	content.add_child(row)
	row.add_child(_preview())
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 10)
	row.add_child(form)
	_name.text = "Johann"
	_name.max_length = 18
	form.add_child(_line("Name", _name))
	for place: String in Talk.ORIGINS:
		_origin.add_item(place)
	form.add_child(_line("Herkunft", _origin))
	form.add_child(_line("Bart", _options(BEARDS, "beard", 1)))
	form.add_child(_line("Kopf", _options(HEADS, "head", 0)))
	for key: String in CHOICES:
		form.add_child(_line(CHOICES[key][0], _swatches(key, CHOICES[key][1])))
	var go := button("Aufbrechen", _finish)
	go.focus_mode = Control.FOCUS_ALL
	form.add_child(go)
	_name.text_submitted.connect(func(_text: String) -> void: _finish())
	go.ready.connect(go.grab_focus)


func _process(delta: float) -> void:
	_model.advance(0.0, delta)
	_model.rotation.y = lerp_angle(_model.rotation.y, _turn, 1.0 - exp(-6.0 * delta))


func _finish() -> void:
	var chosen := _name.text.strip_edges()
	ready_to_play.emit(chosen if chosen else "Johann", _origin.get_item_text(_origin.selected), look)


func _preview() -> Control:
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(300, 470)
	frame.stretch = true
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	frame.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.16, 0.18, 0.21)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.62, 0.70, 0.85)
	world.environment.ambient_light_energy = 0.55
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.6, 0)
	sun.light_color = Color(1.0, 0.92, 0.80)
	sun.light_energy = 1.25
	view.add_child(sun)
	_camera.position = Vector3(0, 1.12, 3.1)
	_camera.fov = 36.0
	view.add_child(_camera)
	_model.look = look
	view.add_child(_model)
	frame.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_turn += event.relative.x * 0.012)
	return frame


func _line(title: String, field: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	var label := text_line(title)
	label.custom_minimum_size.x = 110
	line.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(field)
	return line


func _options(values: Dictionary, key: String, start: int) -> OptionButton:
	var field := OptionButton.new()
	for title: String in values:
		field.add_item(title)
	field.select(start)
	field.item_selected.connect(func(index: int) -> void: _set_look(key, values.values()[index]))
	return field


func _swatches(key: String, colors: Array) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	for color: String in colors:
		var swatch := Button.new()
		swatch.toggle_mode = true
		swatch.button_group = group
		swatch.focus_mode = Control.FOCUS_NONE
		swatch.custom_minimum_size = Vector2(44, 32)
		for style: String in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(color)
			box.set_corner_radius_all(4)
			box.set_border_width_all(3 if style == "pressed" else 1)
			box.border_color = Color(0.95, 0.75, 0.35) if style != "normal" else Color(0.4, 0.35, 0.28)
			swatch.add_theme_stylebox_override(style, box)
		swatch.button_pressed = color == str(look.get(key, Outfit.DEFAULT[key]))
		swatch.pressed.connect(_set_look.bind(key, color))
		line.add_child(swatch)
	return line


func _set_look(key: String, value: Variant) -> void:
	look[key] = value
	_model.wear(look)
