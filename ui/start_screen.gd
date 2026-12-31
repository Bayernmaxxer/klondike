class_name StartScreen
extends Control
## Startbild mit Spielstart, Technik-Angaben und Lizenzen.

const PROBE_PATH := "user://storage_probe.txt"

@onready var _status: Label = %Status
@onready var _license_panel: Control = %LicensePanel
@onready var _license_text: TextEdit = %LicenseText

var _facts := ""


func _ready() -> void:
	_facts = "Version %s\n%s\nSpeichern: %s" % [
		ProjectSettings.get_setting("application/config/version"),
		RenderingServer.get_video_adapter_name(),
		"funktioniert" if can_store(PROBE_PATH) else "nicht möglich",
	]
	_refresh()
	var has_save := not SaveManager.summary(Settings.last_slot).is_empty()
	%PlayButton.text = "Weiterspielen" if has_save else "Neues Spiel"
	%PlayButton.pressed.connect(func() -> void: _play(Settings.last_slot, not has_save))
	%PlayButton.grab_focus()
	%SavesButton.pressed.connect(_show_saves)
	%LicenseButton.pressed.connect(_show_licenses)
	%LicenseClose.pressed.connect(_license_panel.hide)
	print("KLONDIKE_READY")


func _process(_delta: float) -> void:
	_refresh()


func _play(slot: int, fresh: bool) -> void:
	if fresh:
		_create_character(slot)
		return
	if not SaveManager.open(slot):
		_show_saves()
		return
	_enter(slot)


## Neue Figur gestalten, danach beginnt das Spiel.
func _create_character(slot: int) -> void:
	var window := LookWindow.new()
	window.ready_to_play.connect(func(chosen: String, origin: String, look: Dictionary) -> void:
		SaveManager.start_new(slot)
		SaveManager.state.introduce(chosen, origin, look)
		_enter(slot))
	add_child(window)


func _enter(slot: int) -> void:
	Settings.last_slot = slot
	Settings.save()
	get_tree().change_scene_to_file("res://ui/game.tscn")


func _show_saves() -> void:
	var window := SavesWindow.new()
	window.chosen.connect(_play)
	add_child(window)


## Schreibt und liest eine kleine Datei, um den Speicher zu prüfen.
static func can_store(path: String) -> bool:
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		return false
	out.store_string("ok")
	out.close()
	return FileAccess.get_file_as_string(path) == "ok"


func _refresh() -> void:
	_status.text = "%s\n%d Bilder pro Sekunde" % [_facts, Engine.get_frames_per_second()]


func _show_licenses() -> void:
	if _license_text.text.is_empty():
		_license_text.text = Licenses.build_text()
	_license_panel.show()
