extends Node
## Autoload "Settings": gespeicherte Einstellungen.

signal changed

const PATH := "user://settings.cfg"

var quality: Quality.Level = Quality.Level.MEDIUM
var auto_quality := true
var show_stats := true
var winter := true
var last_slot := 1
var volume := 0.8
var music := 0.7
## Dunkle Ränder, Filmkorn und kräftigere Farben.
var film := true
## Zuletzt gespielte Version, damit Neues einmal angekündigt wird.
var seen_version := ""
var is_first_start := true


func _ready() -> void:
	_register_actions()
	if DisplayServer.is_touchscreen_available():
		quality = Quality.Level.LOW
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		is_first_start = false
		seen_version = str(file.get_value("game", "seen_version", ""))
		quality = clampi(file.get_value("graphics", "quality", quality), 0, 2) as Quality.Level
		auto_quality = file.get_value("graphics", "auto", auto_quality)
		show_stats = file.get_value("graphics", "show_stats", show_stats)
		winter = file.get_value("world", "winter", winter)
		volume = clampf(file.get_value("sound", "volume", volume), 0.0, 1.0)
		music = clampf(file.get_value("sound", "music", music), 0.0, 1.0)
		film = file.get_value("graphics", "film", film)
		last_slot = clampi(file.get_value("game", "last_slot", last_slot), 1, 3)
	apply_volume()


func set_quality(level: Quality.Level, automatic := false) -> void:
	quality = level
	auto_quality = automatic
	save()


func set_show_stats(value: bool) -> void:
	show_stats = value
	save()


func set_volume(value: float) -> void:
	volume = value
	apply_volume()
	save()


func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume < 0.01)


func set_music(value: float) -> void:
	music = value
	save()


func set_film(value: bool) -> void:
	film = value
	save()


func set_winter(value: bool) -> void:
	winter = value
	save()


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("graphics", "quality", quality)
	file.set_value("graphics", "auto", auto_quality)
	file.set_value("graphics", "show_stats", show_stats)
	file.set_value("world", "winter", winter)
	file.set_value("sound", "volume", volume)
	file.set_value("sound", "music", music)
	file.set_value("graphics", "film", film)
	file.set_value("game", "last_slot", last_slot)
	file.set_value("game", "seen_version", seen_version)
	file.save(PATH)
	changed.emit()


func _register_actions() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT], "run": [KEY_SHIFT], "menu": [KEY_ESCAPE, KEY_P],
		"use": [KEY_E], "use_second": [KEY_F], "use_third": [KEY_G], "inventory": [KEY_TAB, KEY_I], "journal": [KEY_J], "map": [KEY_M], "whistle": [KEY_H], "cinema": [KEY_C], "steady": [KEY_SPACE],
	}
	var buttons := {"aim": MOUSE_BUTTON_RIGHT, "shoot": MOUSE_BUTTON_LEFT}
	for action: String in buttons:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var click := InputEventMouseButton.new()
			click.button_index = buttons[action]
			InputMap.action_add_event(action, click)
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
