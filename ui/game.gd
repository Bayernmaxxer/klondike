class_name Game
extends Node
## Spielablauf: Ladebild, Region, Bedienung, Menü und Messwerte.

const START_SCREEN := "res://ui/start_screen.tscn"
const SAMPLE_SECONDS := 5.0

@onready var _loading: Control = %Loading
@onready var _bar: ProgressBar = %Bar
@onready var _stats: Label = %Stats
@onready var _menu: Control = %Menu
@onready var _hint: Label = %Hint
@onready var _choice: OptionButton = %QualityChoice

var region: CreekRegion
var controls := ControlInput.new()

var _sample_time := -4.0
var _sample_frames := 0
var _was_captured := false
var _place_fade: Tween
var _tour: JavaScriptObject


func _ready() -> void:
	%Hud.add_child(controls)
	%Hud.move_child(controls, 0)
	controls.hide()
	_setup_menu()
	region = preload("res://world/regions/creek/creek_region.tscn").instantiate()
	region.progress_changed.connect(func(value: float) -> void: _bar.value = value)
	region.built.connect(_start)
	region.place_entered.connect(_show_place)
	add_child(region)


func _start() -> void:
	region.use_controls(controls)
	for place: Dictionary in region.data.places:
		%TravelChoice.add_item(place["name"])
	%TravelChoice.select(-1)
	_offer_tour()
	controls.show()
	_loading.hide()
	%MenuButton.show()
	_hint.text = (
		"Links ziehen: laufen, ganz nach außen: rennen\nRechts wischen: umsehen" if DisplayServer.is_touchscreen_available()
		else "Klicken, um dich umzusehen\nWASD: laufen, Umschalt: rennen, Esc: Menü")
	_hint.show()
	get_tree().create_timer(9.0).timeout.connect(_hint.hide)
	print("KLONDIKE_WORLD_READY")


## Nur in Testversionen: Der Browser-Test springt damit zu den Orten.
func _offer_tour() -> void:
	if OS.is_debug_build() and OS.has_feature("web"):
		_tour = JavaScriptBridge.create_callback(func(arguments: Array) -> void:
			region.travel_to_point(float(arguments[0]), float(arguments[1])))
		JavaScriptBridge.get_interface("window").set("klondikeTravel", _tour)


func _show_place(place_name: String) -> void:
	%Place.text = place_name
	if _place_fade:
		_place_fade.kill()
	_place_fade = create_tween()
	_place_fade.tween_property(%Place, "modulate:a", 1.0, 0.8)
	_place_fade.tween_interval(3.0)
	_place_fade.tween_property(%Place, "modulate:a", 0.0, 1.5)


func _process(delta: float) -> void:
	if region == null or not region.is_built:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	# Esc gibt im Browser zuerst nur die Maus frei. Dann soll das Menü erscheinen.
	if _was_captured and not captured and not _menu.visible:
		_open_menu()
	_was_captured = captured
	_stats.visible = Settings.show_stats
	if Settings.show_stats:
		_stats.text = _stats_text()
	_watch_speed(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") and region.is_built and not _menu.visible:
		_open_menu()


func _stats_text() -> String:
	var size := Vector2(get_window().size) * get_viewport().scaling_3d_scale
	return "%d Bilder pro Sekunde\nGrafik: %s%s, %d × %d\n%d Tsd. Dreiecke, %d Aufrufe" % [
		Engine.get_frames_per_second(), Quality.NAMES[Settings.quality], " (automatisch)" if Settings.auto_quality else "",
		size.x, size.y, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]


func _watch_speed(delta: float) -> void:
	if not Settings.auto_quality or _menu.visible:
		return
	# Hänger durch Tabwechsel nicht mitzählen.
	if delta > 0.5:
		_sample_time = -1.0
		_sample_frames = 0
		return
	_sample_time += delta
	if _sample_time <= 0.0:
		return
	_sample_frames += 1
	if _sample_time >= SAMPLE_SECONDS:
		var better := Quality.advise(Settings.quality, _sample_frames / _sample_time)
		_sample_time = -2.0
		_sample_frames = 0
		if better != Settings.quality:
			Settings.set_quality(better, true)


func _setup_menu() -> void:
	_choice.add_item("Automatisch")
	for level_name in Quality.NAMES:
		_choice.add_item(level_name)
	_choice.select(0 if Settings.auto_quality else Settings.quality + 1)
	_choice.item_selected.connect(func(index: int) -> void:
		if index == 0:
			Settings.set_quality(Settings.quality, true)
		else:
			Settings.set_quality((index - 1) as Quality.Level))
	%StatsToggle.button_pressed = Settings.show_stats
	%StatsToggle.toggled.connect(Settings.set_show_stats)
	%WinterToggle.button_pressed = Settings.winter
	%WinterToggle.toggled.connect(Settings.set_winter)
	%TravelChoice.item_selected.connect(func(index: int) -> void:
		_close_menu()
		region.travel_to(index)
		%TravelChoice.select(-1))
	%MenuButton.pressed.connect(_open_menu)
	%Resume.pressed.connect(_close_menu)
	%Quit.pressed.connect(func() -> void: get_tree().change_scene_to_file(START_SCREEN))


func _open_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_was_captured = false
	controls.release_all()
	region.process_mode = Node.PROCESS_MODE_DISABLED
	_menu.show()


func _close_menu() -> void:
	_menu.hide()
	region.process_mode = Node.PROCESS_MODE_INHERIT
	if not controls.touch_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
