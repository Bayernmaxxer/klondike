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
var camp := Camp.new()
var life := WorldLife.new()
var sounds := Sounds.new()

var _sample_time := -4.0
var _sample_frames := 0
var _was_captured := false
var _place_fade: Tween
var _tour: JavaScriptObject
var _window: GameWindow
var _options: Array[Dictionary] = []
var _since_save := 0.0
var _resting := false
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
	_setup_menu()
	controls.hide()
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
	gold_work.gold_found.connect(func(grams: float) -> void: sounds.play("gold", clampf(0.35 + grams * 0.1, 0.35, 0.9), 0.0))
	gold_work.shoveled.connect(sounds.play.bind("dig", 0.7))
	add_child(sounds)
	region.add_child(camp)
	camp.setup(region, state)
	camp.message.connect(hud.say)
	camp.chopped.connect(sounds.play.bind("chop", 0.7))
	camp.progress_worth_saving.connect(save)
	camp.cook_requested.connect(_open_meal)
	camp.sleep_requested.connect(_sleep)
	region.add_child(life)
	life.setup(region, state, camp, sounds)
	life.message.connect(hud.say)
	life.passed_out.connect(_pass_out)
	region.player.stepped.connect(_step_sound)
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
	shop.traded.connect(sounds.play.bind("coins", 0.6))
	open_window(shop)


func _open_backpack() -> void:
	var window := BackpackWindow.new(state)
	window.place_requested.connect(camp.place)
	window.eaten.connect(sounds.play.bind("eat", 0.6))
	open_window(window)


func _open_meal() -> void:
	var window := MealWindow.new(state)
	window.eaten.connect(sounds.play.bind("eat", 0.6))
	open_window(window)


func _sleep() -> void:
	if _resting:
		return
	_resting = true
	hud.fade_through(func() -> void:
		var hours := state.clock.sleep_hours()
		life.sleep_through(hours)
		save()
		_resting = false
		hud.say("Du hast %d Stunden geschlafen. %s" % [roundi(hours), state.clock.text()]))


## Bewusstlos: Jemand bringt die Figur zum Handelsposten. Das kostet Zeit und etwas Besitz.
func _pass_out() -> void:
	if _resting:
		return
	_resting = true
	state.vitals.health = 1.0
	gold_work.stop_panning()
	hud.fade_through(func() -> void:
		state.clock.hours += 10.0
		state.vitals.load_state({"warmth": 70.0, "food": 45.0, "health": 45.0, "wet": 0.0})
		var lost_gold := state.gold * 0.2
		var lost_money := state.cents / 5
		state.gold -= lost_gold
		state.cents -= lost_money
		state.changed.emit()
		var spot := region.post.to_global(Vector3(0, 0, 6.2))
		region.travel_to_point(spot.x, spot.z)
		_resting = false
		save()
		hud.say("Jemand hat dich halb erfroren gefunden und hergebracht. Es fehlen %s und %s Gold." % [Market.money(lost_money), Market.weight(lost_gold)]))


func _step_sound(_side: String, foot: Vector3, _direction: Vector3, speed: float) -> void:
	var kind := "ground"
	if region.data.water_depth_at(foot.x, foot.z) > 0.08:
		kind = "water"
	elif region.terrain.snow_depth_at(foot.x, foot.z) > 0.03:
		kind = "snow"
	sounds.play("step_%s_%d" % [kind, randi() % 4], clampf(0.16 + speed * 0.06, 0.16, 0.5))


func _find_options() -> Array[Dictionary]:
	var here := region.player.global_position
	var best: Interactable = null
	var nearest := INF
	for entry: Interactable in gold_work.interactables + camp.interactables + [region.post.interactable]:
		var distance := entry.position.distance_to(here)
		if distance < entry.radius and distance < nearest:
			nearest = distance
			best = entry
	var found: Array[Dictionary] = []
	found.assign(best.options.call() if best else gold_work.ground_options())
	if found.is_empty():
		found.assign(camp.wood_options())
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
	if _resting or gold_work.is_busy() or camp.is_busy() or index >= _options.size():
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
	hud.show_day(life.describe())
	hud.show_vitals(state.vitals)
	sounds.loop("pan", 0.5 * clampf(gold_work.run.speed / 1.5, 0.0, 1.0) if gold_work.run and not gold_work.run.is_done() else 0.0, delta)
	if gold_work.run:
		_hint.hide()
		%Place.modulate.a = 0.0
		hud.set_pan_text(_pan_text())
	else:
		_options.clear()
		if not (gold_work.is_busy() or camp.is_busy() or _resting):
			_options = _find_options()
		if _options.size() > 0:
			_hint.hide()
		hud.show_options(_options)


func _unhandled_input(event: InputEvent) -> void:
	if region == null or not region.is_built or _menu.visible or _window:
		return
	if event.is_action_pressed("menu"):
		_open_menu()
	elif event.is_action_pressed("inventory") and not gold_work.is_busy() and not camp.is_busy() and not _resting:
		_open_backpack()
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
	%Volume.value = Settings.volume
	%Volume.value_changed.connect(Settings.set_volume)
	for level in Vitals.DIFFICULTIES:
		%DifficultyChoice.add_item(level)
	%DifficultyChoice.select(state.difficulty)
	%DifficultyChoice.item_selected.connect(func(index: int) -> void: state.difficulty = index)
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
