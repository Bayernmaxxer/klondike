class_name FindsWorld
extends Node3D
## Besondere Orte in der Wildnis. Was gefunden und untersucht ist, steht in state.flags ("find_<id>": seen oder done).

signal message(text: String)
signal discovered(id: String, spot: Vector3)
signal rest_requested
signal gold_found(grams: float)
signal progress_worth_saving
signal picked

const PATH := "res://data/finds/finds.json"
const SEE := 15.0
const MAP_PIECES := 3

static var _data := {}

var interactables: Array[Interactable] = []
var ravens := Ravens.new()
## Solange ein anderer Film läuft, warten neue Funde.
var is_waiting := false
## Lage je Fundort.
var spots := {}

var _region: CreekRegion
var _state: GameState
var _wait := 0.0


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


func setup(region: CreekRegion, state: GameState) -> void:
	_region = region
	_state = state
	add_child(ravens)
	for id: String in data():
		if data()[id].get("region", RegionStore.HOME) == region.id:
			_build(id)


static func has_seen(state: GameState, id: String) -> bool:
	return state.flags.has("find_" + id)


static func is_done(state: GameState, id: String) -> bool:
	return state.flags.get("find_" + id, "") == "done"


static func seen_count(state: GameState) -> int:
	return data().keys().filter(func(id: String) -> bool: return has_seen(state, id)).size()


static func map_pieces(state: GameState) -> int:
	return data().keys().filter(func(id: String) -> bool: return data()[id].get("map", false) and is_done(state, id)).size()


## Wegbeschreibung zum nächsten unentdeckten Ort, "" wenn alles gefunden ist.
func hint(here: Vector3) -> String:
	var nearest := INF
	var goal := Vector3.ZERO
	var over := false
	for id: String in spots:
		var spot: Vector3 = spots[id]
		var distance := Vector2(spot.x - here.x, spot.z - here.z).length()
		if not has_seen(_state, id) and is_open(id) and distance < nearest:
			nearest = distance
			goal = spot
			over = data()[id].get("boat", false)
	if nearest == INF:
		return ""
	var names := ["Norden", "Nordosten", "Osten", "Südosten", "Süden", "Südwesten", "Westen", "Nordwesten"]
	var turn := atan2(goal.x - here.x, here.z - goal.z)
	var boat := " Du brauchst ein Kanu, es liegt auf der anderen Seite des Flusses." if over else ""
	return "Geh nach %s, etwa %d Meter. Da steht etwas, das nicht von allein dort hingekommen ist." % [names[posmod(roundi(turn / (PI / 4.0)), 8)], maxi(50, roundi(nearest / 50.0) * 50)] + boat


## Der Schatzort zählt erst, wenn die Karte vollständig ist.
func is_open(id: String) -> bool:
	return not data()[id].get("needs_map", false) or map_pieces(_state) >= MAP_PIECES


## Vorderseite von Zelt und Hütte, sonst null.
func front(id: String) -> Vector3:
	return (get_node(id) as Node3D).global_basis.z if data()[id]["prop"] in ["cabin", "tent"] else Vector3.ZERO


func _process(delta: float) -> void:
	if _state == null:
		return
	var here := _region.player.global_position
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		_look(here)
	if not _region.underground:
		ravens.update(here, delta)
	else:
		ravens.hide()


func _look(here: Vector3) -> void:
	var nearest := Ravens.REACH
	var goal := Vector3.INF
	for id: String in spots:
		var spot: Vector3 = spots[id]
		var distance := Vector2(spot.x - here.x, spot.z - here.z).length()
		(get_node(id) as Node3D).visible = distance < 260.0 and not _region.underground and is_open(id)
		if has_seen(_state, id) or not is_open(id):
			continue
		if distance < SEE + data()[id].get("size", 0.0) and not _region.underground:
			if is_waiting:
				continue
			_state.flags["find_" + id] = "seen"
			discovered.emit(id, spot)
			progress_worth_saving.emit()
		elif distance < nearest:
			nearest = distance
			goal = spot
	ravens.goal = goal if _state.clock.sun() > 0.02 else Vector3.INF


func _build(id: String) -> void:
	var info: Dictionary = data()[id]
	var at := _find_spot(info["at"][0], info["at"][1], info["place"] == "high", info.get("size", 2.5))
	spots[id] = at
	var node := Node3D.new()
	node.name = id
	add_child(node)
	node.position = at
	node.rotation.y = float(hash(id) % 628) / 100.0
	var prop := Props.spawn(info["prop"], node)
	prop.rotation.z = info.get("tilt", 0.0)
	if info.has("extra"):
		Props.spawn(info["extra"], node, Vector3(0.6, _region.terrain.top_at(at.x, at.z) - at.y, 3.4))
	_block(id, node)
	interactables.append(Interactable.new(at, 3.0 + info.get("size", 0.0) * 0.4, _options.bind(id)))
	if is_done(_state, id):
		_show_done(id)


func _block(id: String, node: Node3D) -> void:
	match data()[id]["prop"]:
		"cabin":
			Props.block(node, Vector3(0, 1.4, 0), Vector3(5.4, 3.0, 4.6))
		"boat":
			Props.block(node, Vector3(0, 0.3, 0), Vector3(1.4, 0.8, 4.8))
		"antlers":
			pass
		"tent":
			Props.block(node, Vector3(0, 0.8, 0), Vector3(2.0, 1.6, 2.2))
		_:
			Props.block(node, Vector3(0, 0.6, 0), Vector3(1.0, 1.6, 1.0))


func _options(id: String) -> Array[Dictionary]:
	if not is_open(id) or is_done(_state, id):
		return []
	var info: Dictionary = data()[id]
	var tool: String = info.get("tool", "")
	var ready := tool.is_empty() or _state.backpack.has(tool)
	return [{"text": info["action"], "call": search.bind(id), "enabled": ready, "note": "" if ready else "Dafür brauchst du: %s." % Backpack.info(tool)["name"]}]


func search(id: String) -> void:
	var info: Dictionary = data()[id]
	if info.get("rest", false):
		rest_requested.emit()
		return
	if info.has("item") and not _state.backpack.add(info["item"], info["count"]):
		message.emit("Dein Rucksack ist zu voll.")
		return
	_state.flags["find_" + id] = "done"
	_state.cents += int(info.get("cents", 0))
	if info.has("gold"):
		_state.add_gold(info["gold"])
		gold_found.emit(info["gold"])
	if info.has("reveal"):
		var spot: Vector3 = spots[id]
		_state.explored.reveal(spot.x, spot.z, info["reveal"])
	_state.changed.emit()
	picked.emit()
	var words: String = info["after"]
	if info.get("map", false):
		var pieces := map_pieces(_state)
		words += "\nKartenstück %d von %d." % [pieces, MAP_PIECES] if pieces < MAP_PIECES else "\nDie Karte ist vollständig! Der Ort ist jetzt eingezeichnet."
	message.emit(words)
	_show_done(id)
	progress_worth_saving.emit()


func _show_done(id: String) -> void:
	if id == "treasure":
		var node := get_node(id) as Node3D
		if not node.has_node("Chest"):
			Props.spawn("chest", node, Vector3(0.9, 0.02, 0.9), 0.5).name = "Chest"


## Ebene, freie Stelle in der Nähe (oder die höchste).
func _find_spot(x: float, z: float, high: bool, size: float) -> Vector3:
	var best := Vector3(x, 0, z)
	var lowest := INF
	var reach := 70 if high else 34
	for dz in range(-reach, reach + 1, 5 if high else 4):
		for dx in range(-reach, reach + 1, 5 if high else 4):
			var at := Vector3(x + dx, 0, z + dz)
			at.y = _region.data.height_at(at.x, at.z)
			var cost := -at.y if high else Vector2(dx, dz).length() * 0.02
			for i in 6:
				var turn := TAU * i / 6.0
				var beside := Vector2(at.x + cos(turn) * size, at.z + sin(turn) * size)
				cost += absf(_region.data.height_at(beside.x, beside.y) - at.y) * (0.3 if high else 1.0)
				if maxf(absf(beside.x), absf(beside.y)) > RegionData.PLAY_RADIUS - 20.0:
					cost += 50.0
				if _region.data.water_depth_at(beside.x, beside.y) > 0.01:
					cost += 50.0
			var tree := _region.vegetation.nearest_tree(at, size + 2.5)
			if tree.is_finite():
				cost += 5.0 + (size + 2.5 - Vector2(tree.x - at.x, tree.z - at.z).length()) * 2.0
			if cost < lowest:
				lowest = cost
				best = at
	best.y += _region.terrain.snow_depth_at(best.x, best.z) * 0.45
	return best
