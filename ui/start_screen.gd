class_name StartScreen
extends Control
## Startbild mit Spielstart, Technik-Angaben und Lizenzen.

const PROBE_PATH := "user://storage_probe.txt"

@onready var _status: Label = %Status
@onready var _license_panel: Control = %LicensePanel
@onready var _license_text: TextEdit = %LicenseText

var _facts := ""
var _score := Score.new()
var _time := 0.0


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
	_set_scene()
	print("KLONDIKE_READY")


func _process(delta: float) -> void:
	_refresh()
	# Langsame Fahrt ins Bild.
	_time += delta
	%Background.pivot_offset = size * Vector2(0.62, 0.55)
	%Background.scale = Vector2.ONE * (1.0 + 0.09 * (0.5 - 0.5 * cos(_time * 0.045)))
	_place_snow()


## Bild abdunkeln, wo die Schrift steht, Schneetreiben und Musik.
func _set_scene() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([Color(0.02, 0.025, 0.04, 0.72), Color(0.02, 0.025, 0.04, 0.12), Color(0, 0, 0, 0.0)])
	var shade := GradientTexture2D.new()
	shade.gradient = gradient
	shade.width = 256
	shade.height = 4
	%Shade.texture = shade
	var flake := GradientTexture2D.new()
	flake.width = 16
	flake.height = 16
	flake.fill = GradientTexture2D.FILL_RADIAL
	flake.fill_from = Vector2(0.5, 0.5)
	flake.fill_to = Vector2(0.5, 0.0)
	flake.gradient = Gradient.new()
	flake.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
	var snow: CPUParticles2D = %Snow
	snow.texture = flake
	snow.amount = 170
	snow.lifetime = 11.0
	snow.preprocess = 11.0
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	snow.direction = Vector2(0.55, 1.0)
	snow.spread = 14.0
	snow.gravity = Vector2(4, 3)
	snow.initial_velocity_min = 45.0
	snow.initial_velocity_max = 130.0
	snow.scale_amount_min = 0.14
	snow.scale_amount_max = 0.62
	_place_snow()
	add_child(_score)
	_score.play("title", 0.9)


func _place_snow() -> void:
	%Snow.position = Vector2(size.x * 0.4, size.y * 0.3)
	%Snow.emission_rect_extents = Vector2(size.x * 0.75, size.y * 0.7)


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
		_enter(slot, true))
	add_child(window)


func _enter(slot: int, fresh := false) -> void:
	Game.shows_films = true
	Game.is_fresh = fresh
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
