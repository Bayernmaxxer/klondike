class_name QuestLog
extends RefCounted
## Kleine Aufträge. Der Fortschritt steht in GameState.quests: Schrittnummer oder DONE.

signal changed

const FILE := "res://data/quests/quests.json"
const DONE := 100

static var _data := {}

var _state: GameState


func _init(state: GameState) -> void:
	_state = state


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


## In dieser Region liegen die Orte des Auftrags.
static func region(id: String) -> String:
	return data()[id].get("region", RegionStore.HOME)


## Manche Aufträge ("again": Stunden) gibt es nach einer Pause wieder.
func is_open(id: String) -> bool:
	if not _state.quests.has(id):
		return true
	return is_done(id) and data()[id].has("again") and _state.clock.hours - float(_state.flags.get("done_" + id, "0")) >= float(data()[id]["again"])


func is_done(id: String) -> bool:
	return step(id) == DONE


## -1 = noch nicht angenommen.
func step(id: String) -> int:
	return int(_state.quests.get(id, -1))


func current(id: String) -> Dictionary:
	var at := step(id)
	return data()[id]["steps"][at] if at >= 0 and at < DONE else {}


## Falsch, wenn mitgegebene Dinge nicht in den Rucksack passen.
func start(id: String) -> bool:
	var gives: Dictionary = data()[id].get("gives", {})
	var given := {}
	for item: String in gives:
		if not _state.backpack.add(item, int(gives[item])):
			for other: String in given:
				_state.backpack.remove(other, given[other])
			return false
		given[item] = int(gives[item])
	_state.quests[id] = 0
	changed.emit()
	return true


func advance(id: String) -> void:
	_state.quests[id] = step(id) + 1
	changed.emit()


## Letzter Schritt erreicht und alles dabei?
func ready(id: String) -> bool:
	var now := current(id)
	if now.is_empty() or step(id) != data()[id]["steps"].size() - 1:
		return false
	if now.has("bring") and _state.backpack.count(now["bring"]) < int(now["count"]):
		return false
	return _state.gold >= float(now.get("gold", 0.0))


## Beendet den Auftrag und liefert den Lohn in Cent.
func finish(id: String, cents := -1) -> int:
	var paid := cents if cents >= 0 else int(data()[id]["cents"])
	_state.quests[id] = DONE
	if data()[id].has("again"):
		_state.flags["done_" + id] = "%.1f" % _state.clock.hours
	_state.cents += paid
	_state.stats["earned"] += paid
	var fame: Dictionary = data()[id]["fame"]
	for group: String in fame:
		_state.fame[group] = _state.fame.get(group, 0) + int(fame[group])
	_state.changed.emit()
	changed.emit()
	return paid


func active() -> Array[String]:
	var found: Array[String] = []
	for id: String in data():
		if step(id) >= 0 and step(id) < DONE:
			found.append(id)
	return found


func done_count() -> int:
	return data().keys().filter(is_done).size()


## Prüft Ortsziele. Liefert den Fundtext, wenn die Figur gerade angekommen ist.
func arrive(place: Vector3, here := RegionStore.HOME) -> String:
	for id in active():
		if region(id) != here:
			continue
		var now := current(id)
		if now.has("radius") and Vector2(now["x"] - place.x, now["z"] - place.z).length() < now["radius"]:
			advance(id)
			return now["found"]
	return ""
