class_name Sounds
extends Node
## Spielt Geräusche ab. Die Dateien erzeugt tools/audio/make_sounds.py.

const FOLDER := "res://assets/sounds/"

var _loops := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


static func stream(name: String, looping := false) -> AudioStreamWAV:
	var sound: AudioStreamWAV = load(FOLDER + name + ".wav")
	if looping and sound.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_begin = 0
		sound.loop_end = roundi(sound.get_length() * sound.mix_rate)
	return sound


func play(name: String, volume := 1.0, pitch_range := 0.08) -> void:
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream(name)
	player.volume_db = linear_to_db(volume)
	player.pitch_scale = randf_range(1.0 - pitch_range, 1.0 + pitch_range)
	player.play()


## Dauergeräusch mit weichem Übergang zur neuen Lautstärke. 0 schaltet es ab.
func loop(name: String, volume: float, delta: float) -> void:
	if not _loops.has(name):
		if volume <= 0.001:
			return
		var player := AudioStreamPlayer.new()
		player.stream = stream(name, true)
		player.volume_db = -60.0
		add_child(player)
		player.play(randf() * 3.0)
		_loops[name] = {"player": player, "volume": 0.0}
	var entry: Dictionary = _loops[name]
	entry["volume"] = lerpf(entry["volume"], volume, 1.0 - exp(-2.5 * delta))
	var player: AudioStreamPlayer = entry["player"]
	if entry["volume"] < 0.002 and volume <= 0.001:
		player.queue_free()
		_loops.erase(name)
	else:
		player.volume_db = linear_to_db(maxf(entry["volume"], 0.001))
