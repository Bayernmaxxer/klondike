class_name StartScreen
extends Control
## Startbild von M0: zeigt, ob Engine, Renderer und Speicher im Browser laufen.

const PROBE_PATH := "user://storage_probe.txt"

@onready var _status: Label = %Status

var _facts := ""


func _ready() -> void:
	_facts = "Version %s\n%s\nSpeichern: %s" % [
		ProjectSettings.get_setting("application/config/version"),
		RenderingServer.get_video_adapter_name(),
		"funktioniert" if can_store(PROBE_PATH) else "nicht möglich",
	]
	_refresh()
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
