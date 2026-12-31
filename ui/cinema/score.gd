class_name Score
extends Node
## Musik: einzelne Stücke mit langen Pausen, damit Wind und Schnee zu hören bleiben. Erzeugt von tools/audio/make_music.py.

const FOLDER := "res://assets/music/"
const FADE := 2.5
const PAUSE := Vector2(70.0, 170.0)

## Pause bis zum nächsten Stück in Sekunden.
var wait := 25.0
var current := ""

var _player := AudioStreamPlayer.new()
var _old := AudioStreamPlayer.new()
var _level := 0.0
var _goal := 0.0
var _old_level := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)
	add_child(_old)
	_player.finished.connect(func() -> void:
		current = ""
		wait = randf_range(PAUSE.x, PAUSE.y))


## Beginnt ein Stück sofort und blendet das laufende aus.
func play(name: String, level := 1.0) -> void:
	if current == name and _player.playing:
		_goal = level
		return
	var free := _old
	_old = _player
	_old_level = _level
	_player = free
	_player.stop()
	_player.stream = load(FOLDER + name + ".ogg")
	current = name
	_level = 0.35 * level
	_goal = level
	_apply()
	_player.play()


func fade_out() -> void:
	_goal = 0.0


## Unterwegs: nach einer Pause beginnt ein Stück, das zur Tageszeit passt.
func wander(is_night: bool, delta: float) -> void:
	if current != "":
		return
	wait -= delta
	if wait <= 0.0:
		play("night" if is_night else "wander", 0.75)


func _process(delta: float) -> void:
	_level = move_toward(_level, _goal, delta / FADE)
	_old_level = move_toward(_old_level, 0.0, delta / FADE)
	if _old_level <= 0.0 and _old.playing:
		_old.stop()
	if _goal <= 0.0 and _level <= 0.0 and _player.playing:
		_player.stop()
		current = ""
		wait = randf_range(PAUSE.x, PAUSE.y)
	_apply()


func _apply() -> void:
	_player.volume_db = linear_to_db(maxf(_level * Settings.music, 0.0001))
	_old.volume_db = linear_to_db(maxf(_old_level * Settings.music, 0.0001))
