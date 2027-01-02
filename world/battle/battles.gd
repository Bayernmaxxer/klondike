class_name Battles
extends Node3D
## Gefechte draußen in der Wildnis: Zwei Gruppen geraten aneinander. Die Figur kann zusehen, sich einmischen,
## vorbeigehen oder hinterher Verwundete verbinden und Gefallene durchsuchen. Gruppen und Gründe stehen in data/battles/battles.json.

signal message(text: String)
signal shot(distance: float)
signal wounded(power: float)
signal ended(fight: String, winner: String)
signal progress_worth_saving
signal looted

const FILE := "res://data/battles/battles.json"
## Spielstunden zwischen zwei zufälligen Gefechten.
const PAUSE := 8.0
const FIRST_DAY := 2
const GAP := 52.0
const AWAY := 260.0
const LONGEST := 170.0
const HIT_CHANCE := 0.17
const PLAYER_CHANCE := 0.34
const PLAYER_POWER := 0.9
## Eine Waffenruhe hält so viele Spielstunden.
const TRUCE_HOURS := 168.0

static var _data := {}

var is_free := Callable()
var enabled := true
var fight := ""
var fighters: Array[Fighter] = []
var interactables: Array[Interactable] = []
var center := Vector3.ZERO
## Gruppen, auf die die Figur in diesem Gefecht geschossen hat.
var hostile: Array[int] = [0, 0]
var is_over := false

var _region: CreekRegion
var _state: GameState
var _quests: QuestLog
var _wait := 6.0
var _time := 0.0
var _sides: Array[String] = ["", ""]


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func has_truce(state: GameState) -> bool:
	return state.clock.hours < float(state.flags.get("truce_until", "0"))


static func candidates(state: GameState) -> Array[String]:
	var found: Array[String] = []
	for id: String in data()["fights"]:
		var info: Dictionary = data()["fights"][id]
		if info["region"] != state.region or ("steinbach" in info["sides"] and has_truce(state)):
			continue
		for i in int(info["weight"]):
			found.append(id)
	return found


func setup(region: CreekRegion, state: GameState, quests: QuestLog) -> void:
	_region = region
	_state = state
	_quests = quests


func is_active() -> bool:
	return not fight.is_empty()


func group(side: int) -> Dictionary:
	return data()["groups"][_sides[side]]


func standing(side: int) -> int:
	return fighters.filter(func(f: Fighter) -> bool: return f.side == side and f.is_standing()).size()


func _process(delta: float) -> void:
	if _state == null:
		return
	visible = not _region.underground
	if is_active():
		_run(delta)
		return
	_wait -= delta
	if _wait > 0.0 or not enabled:
		return
	_wait = 1.5
	if _start_ordered():
		return
	if not _state.flags.has("last_fight"):
		_state.flags["last_fight"] = str(_state.clock.hours - PAUSE + 2.0)
	var here := _region.player.global_position
	if _state.clock.day() < FIRST_DAY or _state.clock.hours - float(_state.flags["last_fight"]) < PAUSE or _state.clock.sun() < 0.15:
		return
	if _region.underground or not is_free.call() or _near_people(here, 150.0):
		return
	var choices := candidates(_state)
	if choices.is_empty():
		return
	var ahead := -_region.camera_rig.global_basis.z
	for i in 10:
		var way := Vector3(ahead.x, 0, ahead.z).normalized().rotated(Vector3.UP, randf_range(-1.0, 1.0))
		if begin(choices.pick_random(), here + way * randf_range(105.0, 140.0)):
			message.emit("Schüsse in der Ferne! Sie kommen aus %s." % _direction(here))
			return


## Auftrag, dessen Schritt gerade auf ein Gefecht wartet, oder "".
func _ordered() -> String:
	for id in _quests.active():
		if _quests.current(id).has("battle") and QuestLog.region(id) == _region.id:
			return id
	return ""


func _start_ordered() -> bool:
	var id := _ordered()
	if id.is_empty() or _region.underground:
		return false
	var now := _quests.current(id)
	var spot := Vector3(now["x"], 0, now["z"])
	var here := _region.player.global_position
	if Vector2(here.x - spot.x, here.z - spot.z).length() > 160.0:
		return false
	for i in 12:
		if begin(now["battle"], spot + Vector3(randf_range(-3, 3) * i, 0, randf_range(-3, 3) * i)):
			return true
	return false


## Stellt beide Gruppen auf. Falsch, wenn dort kein Platz ist.
func begin(id: String, place: Vector3) -> bool:
	clear()
	if maxf(absf(place.x), absf(place.z)) > RegionData.PLAY_RADIUS - 60.0 or _near_people(place, 90.0):
		return false
	var info: Dictionary = data()["fights"][id]
	var lines: Array = []
	for turn: float in [0.0, 0.8, 1.6, 2.4]:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, turn)
		lines = [_line(place, axis, -1.0, _men(info, 0)), _line(place, axis, 1.0, _men(info, 1))]
		if not lines[0].is_empty() and not lines[1].is_empty():
			break
	if lines[0].is_empty() or lines[1].is_empty():
		return false
	fight = id
	center = _floor(place.x, place.z)
	is_over = false
	_time = 0.0
	hostile = [0, 0]
	_sides = [info["sides"][0], info["sides"][1]]
	for side in 2:
		var who := group(side)
		for i: int in (lines[side] as Array).size():
			var look: Dictionary = (who["look"] as Dictionary).duplicate()
			if not look.has("hair"):
				look.merge(Troops.uniform(look["coat"], look["trousers"], i))
			var fighter := Fighter.new()
			add_child(fighter)
			fighter.setup(side, who["kinds"][i % (who["kinds"] as Array).size()], look, i < int(who["mounted"]), _floor)
			var spot: Vector3 = lines[side][i]
			var back := (spot - center).normalized()
			fighter.global_position = _floor(spot.x + back.x * 9.0, spot.z + back.z * 9.0)
			fighter.rotation.y = atan2(-back.x, -back.z)
			fighter.go_to(spot)
			fighter.fired.connect(_on_fired)
			fighters.append(fighter)
	_state.flags["last_fight"] = str(_state.clock.hours)
	return true


func clear() -> void:
	for fighter in fighters:
		fighter.queue_free()
	fighters.clear()
	interactables.clear()
	fight = ""
	_wait = 6.0


## Wen trifft ein Schuss der Figur? `limit` ist die Entfernung zu Wand oder Beute davor.
func aim_at(from: Vector3, way: Vector3, limit: float) -> Fighter:
	var best: Fighter = null
	for fighter in fighters:
		if not fighter.is_standing():
			continue
		var feet := fighter.global_position
		var top := fighter.chest() + Vector3.UP * 0.42
		var pair := Geometry3D.get_closest_points_between_segments(from, from + way * Hunting.RANGE, feet, top)
		var distance := from.distance_to(pair[0])
		if distance < limit and pair[0].distance_to(pair[1]) < 0.3 + distance * 0.0025:
			best = fighter
			limit = distance
	return best


## Die Figur hat jemanden getroffen und damit Partei ergriffen.
func take_hit(fighter: Fighter) -> void:
	if hostile[fighter.side] == 0 and not is_over:
		message.emit("%s schießen jetzt auch auf dich!" % ("Die " + group(fighter.side)["name"] if group(fighter.side)["name"] != "US-Kavallerie" else "Die Reiter der US-Kavallerie"))
	hostile[fighter.side] += 1
	if fighter.hit(70.0):
		_change_fame(fighter.side, -1)
		if is_over:
			_offer(fighter)
	if Duty.post(_state) == _sides[fighter.side]:
		# Wer auf die eigenen Leute schießt, ist die Uniform los.
		_state.backpack.remove(Duty.UNIFORM[_sides[fighter.side]])
		Duty.leave(_state)
		message.emit("Du hast auf deine eigenen Leute geschossen. Deinen Posten bist du los.")


func _run(delta: float) -> void:
	var here := _region.player.global_position
	_time += delta
	for fighter in fighters:
		fighter.visible = fighter.mood != "flee" or fighter.global_position.distance_to(center) < 150.0
		if fighter.visible:
			fighter.advance(delta)
	if here.distance_to(center) > AWAY or _time > LONGEST * 3.0:
		# Wer zu früh geht, hat nichts zu berichten. Ein Auftrag beginnt dann von vorn.
		clear()
		return
	if is_over:
		return
	for fighter in fighters:
		if fighter.mood == "fight":
			if not is_instance_valid(fighter.target) or (fighter.target is Fighter and not (fighter.target as Fighter).is_standing()) or randf() < delta * 0.12:
				fighter.target = _pick_target(fighter)
				# Ab und zu ein paar Schritte weiter in neue Deckung.
				if randf() < 0.35:
					var shift := Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
					var spot := fighter.global_position + shift
					if _is_good(spot):
						fighter.go_to(_floor(spot.x, spot.z))
	for side in 2:
		var men := fighters.filter(func(f: Fighter) -> bool: return f.side == side).size()
		if standing(side) * 3 <= men or (_time > LONGEST and standing(side) <= standing(1 - side)):
			_finish(1 - side)
			return


func _pick_target(fighter: Fighter) -> Node3D:
	var player := _region.player
	if hostile[fighter.side] > 0 and randf() < 0.4 and player.global_position.distance_to(fighter.global_position) < 110.0:
		return player
	var foes := fighters.filter(func(f: Fighter) -> bool: return f.side != fighter.side and f.is_standing())
	return foes.pick_random() if not foes.is_empty() else null


func _on_fired(fighter: Fighter) -> void:
	var here := _region.player.global_position
	shot.emit(fighter.global_position.distance_to(here))
	if is_over or fighter.target == null:
		return
	if fighter.target is Player:
		var distance := fighter.global_position.distance_to(here)
		if randf() < PLAYER_CHANCE * (1.0 - 0.6 * smoothstep(20.0, 110.0, distance)) and not _is_covered(fighter.muzzle(), here + Vector3.UP * 1.1):
			wounded.emit(PLAYER_POWER)
		return
	if randf() < HIT_CHANCE:
		(fighter.target as Fighter).hit(randf_range(45.0, 110.0))


## Steht etwas zwischen Schütze und Figur?
func _is_covered(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to)
	ray.exclude = [_region.player.get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _finish(winner: int) -> void:
	is_over = true
	var loser := 1 - winner
	var away := Vector3.ZERO
	for fighter in fighters:
		if fighter.side == loser:
			away += fighter.global_position - center
	away = Vector3(away.x, 0, away.z).normalized()
	for fighter in fighters:
		if fighter.side == loser:
			fighter.flee(away)
		else:
			fighter.rest()
	for fighter in fighters:
		if not fighter.is_standing():
			_offer(fighter)
	var words := "Das Gefecht ist vorbei. Die %s ziehen sich zurück." % group(loser)["name"]
	if group(loser)["name"] == "US-Kavallerie":
		words = "Das Gefecht ist vorbei. Die US-Kavallerie zieht sich zurück."
	if hostile[loser] > 0 and hostile[winner] == 0:
		_change_fame(winner, 2)
		words += " Die Sieger nicken dir zu."
	var dead := fighters.filter(func(f: Fighter) -> bool: return f.is_dead).size()
	if interactables.size() > dead:
		words += " Im Schnee sitzen noch Verwundete."
	if dead > 0:
		words += " Nicht alle stehen wieder auf."
	message.emit(words)
	var order := _ordered()
	if order and _quests.current(order)["battle"] == fight:
		_quests.advance(order)
	ended.emit(fight, _sides[winner])
	progress_worth_saving.emit()


func _offer(fighter: Fighter) -> void:
	interactables.append(Interactable.new(fighter.global_position, 2.2, _wounded_options.bind(fighter)))


func _wounded_options(fighter: Fighter) -> Array[Dictionary]:
	if fighter.is_dead:
		if fighter.is_looted:
			return []
		return [{"text": "Gefallenen ausrauben (%s)" % group(fighter.side)["name"], "call": loot.bind(fighter),
			"note": "Seine Leute sind noch hier und sehen dir zu." if _is_watched(fighter) else ""}]
	if fighter.is_bandaged:
		return []
	return [{"text": "Wunde verbinden (%s)" % group(fighter.side)["name"], "call": bandage.bind(fighter)}]


## Nimmt einem Gefallenen Geld, Gold und Vorräte ab. Stehen seine Leute noch da, vergessen sie das nicht.
func loot(fighter: Fighter) -> void:
	if not fighter.is_dead or fighter.is_looted:
		return
	fighter.is_looted = true
	var pockets: Dictionary = group(fighter.side)["loot"]
	var cents := roundi(randi_range(int(pockets["cents"][0]), int(pockets["cents"][1])) / 5.0) * 5
	_state.cents += cents
	var found: Array[String] = [Market.money(cents)]
	if pockets.has("gold"):
		var grams := randf_range(pockets["gold"][0], pockets["gold"][1])
		_state.add_gold(grams)
		found.append("%s Gold" % Market.weight(grams))
	var left := false
	for item: String in pockets["items"]:
		if randf() < 0.3:
			continue
		var amount := randi_range(int(pockets["items"][item][0]), int(pockets["items"][item][1]))
		if _state.backpack.add(item, amount):
			found.append("%d × %s" % [amount, Backpack.info(item)["name"]])
		else:
			left = true
	_state.stats["looted"] = int(_state.stats.get("looted", 0)) + 1
	var words := "Du findest: %s." % ", ".join(found)
	if left:
		words += " Für den Rest ist dein Rucksack zu voll."
	if _is_watched(fighter):
		_change_fame(fighter.side, -1)
		words += " Seine Leute haben es gesehen. Dein Ruf bei ihnen sinkt."
	_state.changed.emit()
	looted.emit()
	message.emit(words)
	progress_worth_saving.emit()


## Gehören die Sieger, die noch auf dem Platz stehen, zu dem Gefallenen?
func _is_watched(fighter: Fighter) -> bool:
	return fighters.any(func(f: Fighter) -> bool: return f.side == fighter.side and f.mood == "rest" and f.global_position.distance_to(fighter.global_position) < 70.0)


func bandage(fighter: Fighter) -> void:
	fighter.is_bandaged = true
	_change_fame(fighter.side, 1)
	_state.stats["bandaged"] = int(_state.stats.get("bandaged", 0)) + 1
	message.emit([
		"„Danke. Das vergesse ich dir nicht.“", "„Fester. Ja, so. Danke.“", "„Ich dachte schon, hier kommt keiner mehr vorbei.“",
		"Die Wunde ist sauber verbunden. Gleich helfen ihm die anderen auf."][int(_state.stats["bandaged"]) % 4])
	progress_worth_saving.emit()


func _change_fame(side: int, amount: int) -> void:
	var key: String = group(side)["fame"]
	if key:
		_state.fame[key] = _state.fame.get(key, 0) + amount


func _men(info: Dictionary, side: int) -> int:
	return int(data()["groups"][info["sides"][side]]["men"])


## Plätze quer zur Achse, ein Stück auseinander. Leer, wenn zu wenige gut sind.
func _line(place: Vector3, axis: Vector3, sign: float, count: int) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var across := axis.cross(Vector3.UP)
	for i in count:
		for try_number in 8:
			var spot := place + axis * sign * (GAP / 2.0 + randf_range(-4.0, 5.0)) + across * ((i - (count - 1) / 2.0) * 4.6 + randf_range(-1.2, 1.2))
			if _is_good(spot):
				found.append(_floor(spot.x, spot.z))
				break
	return found if found.size() == count else []


func _is_good(at: Vector3) -> bool:
	var data_here := _region.data
	var high := data_here.height_at(at.x, at.z)
	var slope := absf(data_here.height_at(at.x + 1.5, at.z) - high) + absf(data_here.height_at(at.x, at.z + 1.5) - high)
	return slope < 1.2 and data_here.water_depth_at(at.x, at.z) <= 0.0 and not _region.vegetation.nearest_tree(Vector3(at.x, high, at.z), 1.5).is_finite()


func _floor(x: float, z: float) -> Vector3:
	return Vector3(x, _region.data.height_at(x, z) + _region.terrain.snow_depth_at(x, z) * 0.6, z)


func _near_people(at: Vector3, reach: float) -> bool:
	for town: Town in _region.towns():
		for resident: Resident in town.residents.values():
			if Vector2(resident.global_position.x - at.x, resident.global_position.z - at.z).length() < reach:
				return true
	return _region.post != null and Vector2(_region.post.global_position.x - at.x, _region.post.global_position.z - at.z).length() < reach


func _direction(here: Vector3) -> String:
	return "Richtung " + QuestWorld.direction_text(here, center).get_slice(" nach ", 1)
