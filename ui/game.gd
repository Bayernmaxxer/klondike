class_name Game
extends Node
## Spielablauf: Ladebild, Region, Bedienung, Fenster, Speichern und Messwerte.

const START_SCREEN := "res://ui/start_screen.tscn"
const SAMPLE_SECONDS := 5.0
const AUTOSAVE_SECONDS := 60.0
const KEYS: Array[String] = ["use", "use_second"]

@onready var _loading: Control = %Loading
@onready var _bar: ProgressBar = %Bar
@onready var _stats: Label = %Stats
@onready var _menu: Control = %Menu
@onready var _hint: Label = %Hint
@onready var _choice: OptionButton = %QualityChoice

var region: CreekRegion
var controls := ControlInput.new()
var state: GameState
var gold_work := GoldWork.new()
var hud := PlayHud.new()

var _sample_time := -4.0
var _sample_frames := 0
var _was_captured := false
var _place_fade: Tween
var _tour: JavaScriptObject
var _window: GameWindow
var _options: Array[Dictionary] = []
var _since_save := 0.0
var _market := Market.load_from("res://data/prices/trading_post.json")


func _ready() -> void:
	%Hud.add_child(controls)
	%Hud.move_child(controls, 0)
	%Hud.add_child(hud)
	%Hud.move_child(hud, 1)
	hud.hide()
	if SaveManager.state == null:
		SaveManager.start_new(Settings.last_slot)
	state = SaveManager.state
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
	_start_work()
	controls.show()
	hud.show()
	_loading.hide()
	%MenuButton.show()
	_hint.text = (
		"Links ziehen: laufen, ganz nach außen: rennen\nRechts wischen: umsehen" if DisplayServer.is_touchscreen_available()
		else "Klicken, um dich umzusehen\nWASD: laufen, Umschalt: rennen, E: benutzen, Tab: Rucksack, Esc: Menü")
	_hint.show()
	get_tree().create_timer(9.0).timeout.connect(_hint.hide)
	print("KLONDIKE_WORLD_READY")


func _start_work() -> void:
	region.add_child(gold_work)
	gold_work.setup(region, state)
	gold_work.message.connect(hud.say)
	gold_work.pan_started.connect(hud.show_pan)
	gold_work.pan_ended.connect(hud.show_pan.bind(null))
	gold_work.progress_worth_saving.connect(save)
	region.post.interactable.options = func() -> Array[Dictionary]:
		return [{"text": "Mit dem Händler handeln", "call": _open_shop}]
	state.changed.connect(func() -> void: hud.show_purse(state))
	hud.show_purse(state)
	if state.position.size() == 3:
		region.travel_to_point(state.position[0], state.position[1])
		region.camera_rig.yaw = state.position[2]
	elif state.stats["pans"] == 0:
		hud.say("Geh an den Bach und wasche deine erste Pfanne Gold.")


func save() -> void:
	if not region.is_built:
		return
	var here := region.player.global_position
	state.position = [snappedf(here.x, 0.01), snappedf(here.z, 0.01), snappedf(region.camera_rig.yaw, 0.01)]
	_since_save = 0.0
	if not SaveManager.save():
		hud.say("Speichern nicht möglich. Vielleicht ist der private Modus an.")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and region and region.is_built:
		save()


func open_window(window: GameWindow) -> void:
	_pause()
	_window = window
	%Hud.add_child(window)
	window.closed.connect(func() -> void:
		_window = null
		_resume())


func _open_shop() -> void:
	var shop := ShopWindow.new(state, _market)
	shop.traded.connect(save)
	open_window(shop)


func _find_options() -> Array[Dictionary]:
	var here := region.player.global_position
	var best: Interactable = null
	var nearest := INF
	for entry: Interactable in gold_work.interactables + [region.post.interactable]:
		var distance := entry.position.distance_to(here)
		if distance < entry.radius and distance < nearest:
			nearest = distance
			best = entry
	var found: Array[Dictionary] = []
	found.assign(best.options.call() if best else gold_work.ground_options())
	return found


func _use(index: int) -> void:
	if gold_work.run:
		if index == 0 and gold_work.is_pan_finished():
			gold_work.stop_panning()
			if gold_work.can_wash_at(region.player.global_position):
				gold_work.start_panning()
		elif index == 1:
			gold_work.stop_panning()
			save()
		return
	if gold_work.is_busy() or index >= _options.size():
		return
	if _options[index].get("enabled", true):
		(_options[index]["call"] as Callable).call()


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
	if _was_captured and not captured and not _menu.visible and _window == null:
		_open_menu()
	_was_captured = captured
	_stats.visible = Settings.show_stats
	if Settings.show_stats:
		_stats.text = _stats_text()
	_watch_speed(delta)
	if _menu.visible or _window:
		return
	state.played += delta
	_since_save += delta
	if _since_save > AUTOSAVE_SECONDS and not gold_work.is_busy():
		save()
	if gold_work.run:
		_hint.hide()
		%Place.modulate.a = 0.0
		hud.set_pan_text(_pan_text())
	else:
		_options.clear()
		if not gold_work.is_busy():
			_options = _find_options()
		if _options.size() > 0:
			_hint.hide()
		hud.show_options(_options)


func _unhandled_input(event: InputEvent) -> void:
	if region == null or not region.is_built or _menu.visible or _window:
		return
	if event.is_action_pressed("menu"):
		_open_menu()
	elif event.is_action_pressed("inventory") and not gold_work.is_busy():
		open_window(BackpackWindow.new(state))
	else:
		for i in KEYS.size():
			if event.is_action_pressed(KEYS[i]):
				_hint.hide()
				_use(i)


func _pan_text() -> String:
	if gold_work.is_pan_finished():
		return "%s\n[E]  nächste Pfanne     [F] oder loslaufen: aufstehen" % gold_work.result_text()
	return "Lass die Maus gleichmäßig kreisen (oder halte die Leertaste)\n[F]  abbrechen"


func _stats_text() -> String:
	var size := Vector2(get_window().size) * get_viewport().scaling_3d_scale
	return "%d Bilder pro Sekunde\nGrafik: %s%s, %d × %d\n%d Tsd. Dreiecke, %d Aufrufe" % [
		Engine.get_frames_per_second(), Quality.NAMES[Settings.quality], " (automatisch)" if Settings.auto_quality else "",
		size.x, size.y, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]


func _watch_speed(delta: float) -> void:
	if not Settings.auto_quality or _menu.visible or _window:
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
	%Quit.pressed.connect(func() -> void:
		save()
		get_tree().change_scene_to_file(START_SCREEN))


func _open_menu() -> void:
	_pause()
	_menu.show()


func _close_menu() -> void:
	_menu.hide()
	_resume()


func _pause() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_was_captured = false
	controls.release_all()
	region.process_mode = Node.PROCESS_MODE_DISABLED


func _resume() -> void:
	region.process_mode = Node.PROCESS_MODE_INHERIT
	if not controls.touch_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
