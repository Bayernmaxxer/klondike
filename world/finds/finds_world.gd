class_name FindsWorld
extends Node3D
## Besondere Orte in der Wildnis. Was gefunden und untersucht ist, steht in state.flags ("find_<id>": seen oder done).

signal message(text: String)
signal discovered(id: String, spot: Vector3)
signal rest_requested
signal gold_found(grams: float)
signal progress_worth_saving
signal picked
signal boomed
signal tuned
## Etwas Großes wechselt den Besitzer: "sled" (Gespann) oder "canoe".
signal granted(what: String, spot: Vector3, turn: float)

const PATH := "res://data/finds/finds.json"
const SEE := 15.0
const MAP_PIECES := 3

static var _data := {}

var interactables: Array[Interactable] = []
var ravens := Ravens.new()
## Anstoßen: große Modelle (Mitte, Größe). Kleine stehen in Furniture.SOLID.
const BLOCKS := {
	"cabin": [Vector3(0, 1.4, 0), Vector3(5.0, 3.0, 4.3)], "log_house": [Vector3(0, 1.8, 0), Vector3(8.2, 4.0, 6.0)],
	"church": [Vector3(0, 2.2, 0), Vector3(6.0, 5.0, 10.0)], "sod_house": [Vector3(0, 0.8, -0.9), Vector3(6.2, 1.8, 5.6)],
	"wall_tent": [Vector3(0, 1.2, 0), Vector3(4.6, 2.6, 4.2)], "tent": [Vector3(0, 0.8, 0), Vector3(2.0, 1.6, 2.2)],
	"watchtower": [Vector3(0, 1.5, 0), Vector3(3.6, 4.0, 3.6)], "windlass": [Vector3(0, 0.6, 0), Vector3(1.9, 1.3, 1.4)],
	"sluice": [Vector3(0, 0.5, 0.3), Vector3(0.7, 1.0, 3.6)], "field_gun": [Vector3(0, 0.6, -0.3), Vector3(1.5, 1.2, 2.6)],
	"canoe": [Vector3(0, 0.3, 0), Vector3(0.9, 0.7, 4.6)], "boat": [Vector3(0, 0.3, 0), Vector3(1.4, 0.8, 4.8)],
	"fish_rack_broken": [Vector3(0, 0.8, 0), Vector3(1.8, 1.6, 3.2)], "hide_frame": [Vector3(0, 0.9, 0), Vector3(1.9, 1.8, 0.4)],
	"hay": [Vector3(0, 0.45, 0), Vector3(2.0, 0.9, 0.6)], "workshop": [Vector3(0, 1.5, -1.4), Vector3(7.4, 3.0, 3.4)],
	"burnt_tree": [Vector3(0, 2.0, 0), Vector3(1.0, 4.0, 1.0)], "grave": [Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.3)],
	"hitching_post": [Vector3(0, 0.6, 0), Vector3(3.0, 1.1, 0.2)], "cairn": [Vector3(0, 0.8, 0), Vector3(1.0, 1.6, 1.0)],
}

## Solange ein anderer Film läuft, warten neue Funde.
var is_waiting := false
## Lage je Fundort.
var spots := {}

var _region: CreekRegion
var _state: GameState
var _wait := 0.0
## Hunde, die an einem Fundort warten, je Kennung.
var _dogs := {}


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
	return (get_node(id) as Node3D).global_basis.z if data()[id]["prop"] in ["cabin", "tent"] or data()[id].has("turn") else Vector3.ZERO


func _process(delta: float) -> void:
	if _state == null:
		return
	var here := _region.player.global_position
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		_look(here)
	for id: String in _dogs:
		if here.distance_to(spots[id]) < 90.0:
			for dog: AnimalModel in _dogs[id]:
				# Kommt jemand, heben sie die Köpfe.
				var side := dog.to_local(here)
				dog.head_turn = lerpf(dog.head_turn, clampf(atan2(side.x, side.z), -0.7, 0.7) if here.distance_to(spots[id]) < 25.0 else 0.0, 1.0 - exp(-3.0 * delta))
				dog.advance(0.0, delta)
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
	if info.has("scene") or info.has("mine"):
		_build_scene(id, info)
		return
	var at := _find_spot(info["at"][0], info["at"][1], info["place"] == "high", info.get("size", 2.5))
	spots[id] = at
	var node := Node3D.new()
	node.name = id
	add_child(node)
	node.position = at
	node.rotation.y = float(hash(id) % 628) / 100.0
	if info["prop"] == "parts":
		_build_parts(id, info, node)
		return
	var prop := Props.spawn(info["prop"], node)
	prop.rotation.z = info.get("tilt", 0.0)
	if info.has("extra"):
		Props.spawn(info["extra"], node, Vector3(0.6, _region.terrain.top_at(at.x, at.z) - at.y, 3.4))
	_block(id, node)
	interactables.append(Interactable.new(at, 3.0 + info.get("size", 0.0) * 0.4, _options.bind(id)))
	if is_done(_state, id):
		_show_done(id)


## Lose Dinge zum Mitnehmen. Ist der Fund genommen, sind sie weg.
func _build_parts(id: String, info: Dictionary, node: Node3D) -> void:
	interactables.append(Interactable.new(node.position, 3.0 + info.get("size", 0.0) * 0.4, _options.bind(id)))
	if is_done(_state, id):
		return
	var loot := Node3D.new()
	loot.name = "Loot"
	node.add_child(loot)
	for thing: Array in info["parts"]:
		Furniture.add(loot, thing, true)
		if BLOCKS.has(thing[0]):
			Props.block(loot, BLOCKS[thing[0]][0], BLOCKS[thing[0]][1])
	if info.get("dogs", false):
		_dogs[id] = [] as Array[AnimalModel]
		for i in 6:
			var dog := AnimalModel.new()
			dog.kind = "dog"
			dog.tint = DogSled.COATS[i]
			loot.add_child(dog)
			var at := node.to_global(Vector3(0.45 if i % 2 == 0 else -0.45, 0, DogSled.FIRST_PAIR + DogSled.PAIR_GAP * (i / 2)))
			dog.global_position = Vector3(at.x, _region.data.height_at(at.x, at.z) + _region.terrain.snow_depth_at(at.x, at.z) * 0.3, at.z)
			dog.lying = 1.0 if i != 4 else 0.0
			(_dogs[id] as Array[AnimalModel]).append(dog)


## Mehrere Dinge auf einer gerodeten Lichtung. "scene": [Modell, x, z, Drehung, Länge, Höhe, Größe, Neigung vor, Neigung seitlich]
func _build_scene(id: String, info: Dictionary) -> void:
	var at := Vector3(info["at"][0], 0, info["at"][1])
	at.y = _region.data.height_at(at.x, at.z) + _region.terrain.snow_depth_at(at.x, at.z) * 0.3
	spots[id] = at
	var node := Node3D.new()
	node.name = id
	add_child(node)
	node.position = at
	node.rotation.y = deg_to_rad(info["turn"])
	if info.has("mine"):
		Cave.add_mouth(node, Vector3.UP * 0.1, 0.0, info["mine"])
	for thing: Array in info.get("scene", []):
		var holder := Node3D.new()
		node.add_child(holder)
		var place := node.to_global(Vector3(thing[1], 0, thing[2]))
		var ground := _region.data.height_at(place.x, place.z) + _region.terrain.snow_depth_at(place.x, place.z) * 0.3 - at.y
		holder.position = Vector3(thing[1], ground + (thing[5] if thing.size() > 5 else 0.0), thing[2])
		holder.rotation = Vector3(deg_to_rad(thing[7] if thing.size() > 7 else 0.0), deg_to_rad(thing[3]), deg_to_rad(thing[8] if thing.size() > 8 else 0.0))
		Furniture.add(holder, [thing[0], 0, 0, 0, thing[4] if thing.size() > 4 else 0.0, 0.0, thing[6] if thing.size() > 6 else 1.0], true)
		if BLOCKS.has(thing[0]):
			Props.block(holder, BLOCKS[thing[0]][0], BLOCKS[thing[0]][1])
	# Hier brennt seit Monaten nichts mehr.
	for part in Props.meshes(node):
		for surface in part.mesh.get_surface_count():
			if part.get_surface_override_material(surface) == Props.material("Embers"):
				part.set_surface_override_material(surface, Props.material("Dark"))
	Props.merge(node, 1000.0)
	if not info.has("room"):
		var reach: Array = info.get("use", [0, 0])
		var use := node.to_global(Vector3(reach[0], 0, reach[1]))
		interactables.append(Interactable.new(Vector3(use.x, _region.terrain.top_at(use.x, use.z), use.z), info.get("reach", 3.0), _options.bind(id)))


## Wo man vor der Tür steht, als Ort in der Welt.
func door(id: String, ahead := 0.0) -> Vector3:
	var info: Dictionary = data()[id]
	var at := (get_node(id) as Node3D).to_global(Vector3(info["door"][0], 0, info["door"][1] + ahead))
	return Vector3(at.x, _region.terrain.top_at(at.x, at.z), at.z)


## Verlassene Häuser und Minen, die man betreten kann.
func with_rooms() -> Array:
	return spots.keys().filter(func(id: String) -> bool: return data()[id].has("room"))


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


func options(id: String) -> Array[Dictionary]:
	return _options(id)


func _options(id: String) -> Array[Dictionary]:
	if not is_open(id) or is_done(_state, id):
		return []
	var info: Dictionary = data()[id]
	var tool: String = info.get("tool", "")
	if info.get("feed", false) and _food().is_empty():
		return [{"text": info["action"], "call": search.bind(id), "enabled": false, "note": "Sie haben Hunger. Dafür brauchst du Fleisch oder Fisch."}]
	var ready := tool.is_empty() or _state.backpack.has(tool)
	return [{"text": info["action"], "call": search.bind(id), "enabled": ready, "note": "" if ready else "Dafür brauchst du: %s." % Backpack.info(tool)["name"]}]


## Futter für die Hunde aus dem Rucksack oder "".
func _food() -> String:
	for id: String in DogTeam.FOOD:
		if _state.backpack.has(id):
			return id
	return ""


func search(id: String) -> void:
	var info: Dictionary = data()[id]
	if info.get("rest", false):
		rest_requested.emit()
		return
	var gifts: Dictionary = (info.get("more", {}) as Dictionary).duplicate()
	if info.has("item"):
		gifts[info["item"]] = info["count"]
	var weight := 0.0
	for item: String in gifts:
		weight += float(Backpack.info(item)["weight"]) * int(gifts[item])
	if _state.backpack.weight() + weight > Backpack.CAPACITY + 0.001:
		message.emit("Dein Rucksack ist zu voll.")
		return
	if info.get("feed", false):
		if _food().is_empty():
			return
		_state.backpack.remove(_food())
	for item: String in gifts:
		_state.backpack.add(item, int(gifts[item]))
	_state.flags["find_" + id] = "done"
	_state.cents += int(info.get("cents", 0))
	if info.has("gold"):
		_state.add_gold(info["gold"])
		gold_found.emit(info["gold"])
	if info.has("reveal"):
		var spot: Vector3 = spots[id]
		_state.explored.reveal(spot.x, spot.z, info["reveal"])
	_state.changed.emit()
	match info.get("sound", ""):
		"shot":
			_state.backpack.remove("cartridges")
			boomed.emit()
		"music":
			tuned.emit()
		_:
			picked.emit()
	var words: String = info["after"]
	if info.has("grant"):
		if (_state.sled if info["grant"] == "sled" else _state.canoe).is_empty():
			granted.emit(info["grant"], spots[id], (get_node(id) as Node3D).rotation.y)
		else:
			words = "%s (+ %s)" % [info["already"], Market.money(int(info["cents_instead"]))]
			_state.cents += int(info["cents_instead"])
	if info.get("map", false):
		var pieces := map_pieces(_state)
		words += "\nKartenstück %d von %d." % [pieces, MAP_PIECES] if pieces < MAP_PIECES else "\nDie Karte ist vollständig! Der Ort ist jetzt eingezeichnet."
	message.emit(words)
	_show_done(id)
	progress_worth_saving.emit()


func _show_done(id: String) -> void:
	if get_node(id).has_node("Loot"):
		_dogs.erase(id)
		get_node(id).get_node("Loot").queue_free()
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
