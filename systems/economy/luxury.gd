class_name Luxury
extends RefCounted
## Teure Dinge aus dem Salon Fontaine. Was man einmal besitzt, steht in GameState.luxuries.

const FILE := "res://data/business/luxury.json"
const BAROMETER_HOURS := 8.0
const PAN_BONUS := 1.25
const RELOAD_FACTOR := 0.55
const COMET_SPEED := 1.35
const NEEDS := {"villa": "Erst brauchst du die Villa am Ende der Weststraße.", "horse": "Erst brauchst du überhaupt ein Pferd, und zwar hier am Klondike.", "rifle": "Erst brauchst du ein gewöhnliches Gewehr."}

static var _data := {}
static var _all := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func info(id: String) -> Dictionary:
	if _all.is_empty():
		for group: Dictionary in data().values():
			_all.merge(group["items"])
	return _all[id]


static func exists(id: String) -> bool:
	return data().values().any(func(group: Dictionary) -> bool: return (group["items"] as Dictionary).has(id))


static func has(state: GameState, id: String) -> bool:
	return state.luxuries.has(id)


## Grund, warum etwas nicht zu haben ist, oder "".
static func problem(state: GameState, id: String) -> String:
	var thing := info(id)
	if has(state, id) and not thing.get("again", false):
		return "Gehört dir."
	var need: String = thing.get("needs", "")
	var ready := need.is_empty() or (need == "villa" and state.stashes.has("villa")) or (need == "horse" and not state.horse.is_empty()) or (need == "rifle" and state.backpack.has("rifle"))
	if not ready:
		return NEEDS[need]
	if state.cents < int(thing["cents"]):
		return "Dir fehlen noch %s." % Market.money(int(thing["cents"]) - state.cents)
	if thing.has("item") and not state.backpack.can_add(thing["item"]):
		return "Zu schwer für deinen Rucksack. Räum erst etwas aus."
	return ""


static func buy(state: GameState, id: String) -> bool:
	if not problem(state, id).is_empty():
		return false
	var thing := info(id)
	state.cents -= int(thing["cents"])
	if thing.has("item"):
		state.backpack.add(thing["item"])
	if not has(state, id):
		state.luxuries.append(id)
	if id == "hospital":
		for group: String in ["miners", "traders", "police", "trondek"]:
			state.fame[group] = state.fame.get(group, 0) + 4
	state.changed.emit()
	return true
