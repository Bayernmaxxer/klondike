class_name Encounters
extends Node3D
## Begegnungen unterwegs. Wann jemand zuletzt da war, steht in state.flags ("meet_<id>": "Anzahl:Stunde").

signal talk_requested(stranger: Stranger)

const FILE := "res://data/npcs/strangers.json"
## Spielstunden zwischen zwei Begegnungen.
const PAUSE := 7.0
const AWAY := 95.0

static var _data := {}

var interactables: Array[Interactable] = []
var is_free := Callable()
var enabled := true
var stranger: Stranger

var _region: CreekRegion
var _state: GameState
var _wait := 0.0
var _talked := false


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


func setup(region: CreekRegion, state: GameState) -> void:
	_region = region
	_state = state


static func met(state: GameState, id: String) -> int:
	return int(str(state.flags.get("meet_" + id, "0:0")).get_slice(":", 0))


## Wer könnte jetzt auftauchen?
static func candidates(state: GameState) -> Array[String]:
	var found: Array[String] = []
	for id: String in data():
		var info: Dictionary = data()[id]
		var seen := met(state, id)
		var last := float(str(state.flags.get("meet_" + id, "0:0")).get_slice(":", 1))
		if state.region not in info.get("regions", [RegionStore.HOME]):
			continue
		if state.clock.day() < info["from_day"] or seen >= info["meetings"]:
			continue
		if seen > 0 and state.clock.hours - last < info["again"]:
			continue
		for i in int(info["weight"]):
			found.append(id)
	return found


func _process(delta: float) -> void:
	if _state == null:
		return
	var here := _region.player.global_position
	if stranger:
		stranger.watch(here, delta)
		stranger.visible = not _region.underground
		var distance := stranger.global_position.distance_to(here)
		if distance > AWAY or (_talked and stranger.partner == null and distance > 45.0):
			leave()
		elif stranger.info.get("hold_up", false) and not _talked and distance < 5.5 and is_free.call():
			_talk()
		return
	_wait -= delta
	if _wait > 0.0 or not enabled:
		return
	_wait = 5.0
	var last := float(_state.flags.get("last_meeting", str(_state.clock.hours - PAUSE + 1.5)))
	if not _state.flags.has("last_meeting"):
		_state.flags["last_meeting"] = str(last)
	if _state.clock.hours - last < PAUSE or _state.clock.sun() < 0.05 or not is_free.call():
		return
	if _region.underground or _near_people(here):
		return
	var choices := candidates(_state)
	if not choices.is_empty():
		appear(choices.pick_random())


## In Siedlungen und am Handelsposten sind genug andere Leute.
func _near_people(at: Vector3) -> bool:
	if _region.is_home():
		return Law.in_town(at) or Vector2(at.x - _region.post.global_position.x, at.z - _region.post.global_position.z).length() < 110.0
	return _region.data.place_at(at.x, at.z) >= 0


## Stellt die Person ein Stück voraus an den Weg. Falsch, wenn dort kein Platz ist.
func appear(id: String) -> bool:
	var here := _region.player.global_position
	var ahead := -_region.camera_rig.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	for try_number in 14:
		var way := ahead.rotated(Vector3.UP, randf_range(-0.5, 0.5))
		var at := here + way * randf_range(42.0, 62.0)
		if maxf(absf(at.x), absf(at.z)) > RegionData.PLAY_RADIUS - 15.0 or _near_people(at):
			continue
		at.y = _region.data.height_at(at.x, at.z)
		var slope := absf(_region.data.height_at(at.x + 1.5, at.z) - at.y) + absf(_region.data.height_at(at.x, at.z + 1.5) - at.y)
		if _region.data.water_depth_at(at.x, at.z) > 0.0 or slope > 1.1 or absf(at.y - here.y) > 14.0 or _region.vegetation.nearest_tree(at, 2.2).is_finite():
			continue
		at.y += _region.terrain.snow_depth_at(at.x, at.z) * 0.6
		stranger = Stranger.new()
		add_child(stranger)
		stranger.setup(id, data()[id])
		stranger.global_position = at
		_talked = false
		interactables = [Interactable.new(at, 2.6, func() -> Array[Dictionary]:
			return [{"text": "Mit %s sprechen" % ("dem Fremden" if met(_state, id) == 0 else str(data()[id]["name"])), "call": _talk}])]
		return true
	return false


func leave() -> void:
	if stranger:
		stranger.queue_free()
		stranger = null
	interactables = []
	_wait = 5.0


func _talk() -> void:
	if not _talked:
		_talked = true
		_state.flags["meet_" + stranger.id] = "%d:%.1f" % [met(_state, stranger.id) + 1, _state.clock.hours]
		_state.flags["last_meeting"] = str(_state.clock.hours)
	stranger.partner = _region.player
	talk_requested.emit(stranger)
