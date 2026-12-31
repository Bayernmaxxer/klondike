class_name Moments
extends RefCounted
## Besondere Augenblicke: Beim ersten Mal hält das Spiel kurz inne. Gemerkt in state.flags ("moment_<id>").

const PATH := "res://data/finds/moments.json"

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func has_seen(state: GameState, id: String) -> bool:
	return state.flags.has("moment_" + id)


## Welcher noch nicht erlebte Augenblick passt gerade? Leer, wenn keiner.
static func current(state: GameState, now: Dictionary) -> String:
	for id: String in data():
		if not has_seen(state, id) and _fits(id, state.clock, now):
			return id
	return ""


static func _fits(id: String, clock: GameClock, now: Dictionary) -> bool:
	var sun := clock.sun()
	var low: bool = sun > 0.02 and sun < 0.20 and now["clouds"] < 0.45
	match id:
		"aurora":
			return Daylight.aurora_at(clock.hour(), clock.day(), now["clouds"]) > 0.8
		"dawn":
			return low and clock.hour() < 12.0
		"dusk":
			return low and clock.hour() > 12.0
		"snowfall":
			return now["snow"] > 0.5 and now["wind"] < 2.0 and sun > 0.15
		"storm":
			return now["wind"] > 4.0 and sun > 0.0
	return false
