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
	%PlayButton.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://ui/game.tscn"))
	%LicenseButton.pressed.connect(_show_licenses)
	%LicenseClose.pressed.connect(_license_panel.hide)
	print("KLONDIKE_READY")


func _process(_delta: float) -> void:
	_refresh()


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
