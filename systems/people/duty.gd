class_name Duty
extends RefCounted
## Dienst im Fort oder bei der Kavallerie: Schichten, Rang und Sold. Der Stand steht in GameState.flags.

const FILE := "res://data/npcs/duties.json"
## Ab so vielen Schichten gilt der nächste Rang.
const STEPS: Array[int] = [0, 3, 8, 15]
const RANKS := {
	"police": ["Hilfsmann", "Constable", "Corporal", "Sergeant"],
	"cavalry": ["Rekrut", "Private", "Corporal", "Sergeant"]}
const RAISE := 0.2
const PER_DAY := 2
const UNIFORM := {"police": "red_coat", "cavalry": "blue_coat"}

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func post(state: GameState) -> String:
	return state.flags.get("post", "")


## Wechselt die Truppe. Die Schichten bei der anderen bleiben im Buch stehen.
static func enlist(state: GameState, to: String) -> void:
	state.flags["post"] = to


static func leave(state: GameState) -> void:
	state.flags.erase("post")


static func shifts(state: GameState, at: String) -> int:
	return int(state.flags.get("shifts_" + at, "0"))


static func level(state: GameState, at: String) -> int:
	var found := 0
	for i in STEPS.size():
		if shifts(state, at) >= STEPS[i]:
			found = i
	return found


static func rank(state: GameState, at: String) -> String:
	return RANKS[at][level(state, at)]


static func pay(state: GameState, id: String) -> int:
	return roundi(float(data()[id]["cents"]) * (1.0 + RAISE * level(state, data()[id]["post"])) / 5.0) * 5


static func done_today(state: GameState) -> int:
	var note: String = state.flags.get("duty_day", "0:0")
	return int(note.get_slice(":", 1)) if int(note.get_slice(":", 0)) == state.clock.day() else 0


## Nachtwache gibt es nur abends, alles andere nur am Tag.
static func is_open(state: GameState, id: String) -> bool:
	var info: Dictionary = data()[id]
	if post(state) != info["post"] or done_today(state) >= PER_DAY:
		return false
	var hour := state.clock.hour()
	return (hour >= 18.0 or hour < 3.0) if info.get("night", false) else (hour >= 6.0 and hour < 18.0)


## Bucht eine geleistete Schicht und liefert den Sold.
static func finish(state: GameState, id: String, day: int) -> int:
	var info: Dictionary = data()[id]
	var at: String = info["post"]
	var cents := pay(state, id)
	state.flags["duty_day"] = "%d:%d" % [day, done_today(state) + 1]
	state.flags["shifts_" + at] = str(shifts(state, at) + 1)
	state.cents += cents
	state.stats["earned"] += cents
	state.vitals.food = maxf(10.0, state.vitals.food - float(info["hunger"]))
	if shifts(state, at) % 3 == 0:
		state.fame[at] = state.fame.get(at, 0) + 1
	state.changed.emit()
	return cents
