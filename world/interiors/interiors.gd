class_name Interiors
extends Node3D
## Innenräume der Häuser und die Häuser, die man kaufen kann. Ein Raum wird erst beim Eintreten gebaut, tief unter der
## Landschaft, und beim Hinausgehen wieder abgeräumt. Beschreibung in data/interiors.

signal message(text: String)
signal sleep_requested
signal room_requested
signal meal_requested
signal chest_requested(house: String)
signal talk_requested(resident: Resident, model: PlayerModel)
signal bought
signal picked
signal gold_struck(grams: float)
signal progress_worth_saving
signal books_requested(id: String)
signal help_requested(id: String)
## Etwas in der Villa wird benutzt, siehe Luxury.
signal luxury_used(id: String)

const ROOMS := "res://data/interiors/rooms.json"
const HOUSES := "res://data/interiors/houses.json"
const DEPTH := -420.0
const DRINK_CENTS := 25

static var _rooms := {}
static var _houses := {}

var fade := Callable()
## strike(Ort, danach): Arbeit mit der Spitzhacke.
var strike := Callable()
var interactables: Array[Interactable] = []
## Kennung des Raums, in dem die Figur gerade ist ("dawson/store", "house/west"). Leer = draußen.
var inside := ""

var _region: CreekRegion
var _state: GameState
var _doors: Array[Interactable] = []
var _room: Node3D
var _way_out := Vector3.ZERO
var _out_turn := 0.0
var _busy := false
var _panes := StandardMaterial3D.new()
var _day_lights: Array[OmniLight3D] = []
var _people: Array[PlayerModel] = []
var _time := 0.0
var _line := 0
var _finds: FindsWorld
## Licht in der Hand, nur in alten Minen.
var _hand: OmniLight3D


static func rooms() -> Dictionary:
	if _rooms.is_empty():
		_rooms = JSON.parse_string(FileAccess.get_file_as_string(ROOMS))
	return _rooms


static func houses() -> Dictionary:
	if _houses.is_empty():
		_houses = JSON.parse_string(FileAccess.get_file_as_string(HOUSES))
	return _houses


static func owns(state: GameState, id: String) -> bool:
	return state.stashes.has(id)


func setup(region: CreekRegion, state: GameState, finds: FindsWorld) -> void:
	_finds = finds
	_region = region
	_state = state
	_panes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for town: Town in region.towns():
		for id: String in town.building_ids():
			var key := "%s/%s" % [town.file.get_file().get_basename(), id]
			if rooms()["doors"].has(key):
				town.add_room(id, _town_options.bind(town, id, key))
	for id: String in houses():
		if houses()[id]["region"] == region.id:
			_add_house(id)
	for id: String in finds.with_rooms():
		_doors.append(Interactable.new(finds.door(id), 2.4, _ruin_options.bind(id)))
	interactables.assign(_doors)


func outside() -> Vector3:
	return _way_out


## Häuser der Figur und die, die zu haben sind, für die Karte.
func marks() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in houses():
		if houses()[id]["region"] == _region.id and (owns(_state, id) or _state.flags.has("seen_house_" + id)):
			result.append({"x": float(houses()[id]["x"]), "z": float(houses()[id]["z"]), "kind": "house" if owns(_state, id) else "sale"})
	return result


func buy(id: String) -> void:
	var info: Dictionary = houses()[id]
	if owns(_state, id) or _state.cents < info["cents"]:
		return
	_state.cents -= int(info["cents"])
	_state.stashes[id] = {}
	_state.changed.emit()
	(get_node(id).get_node("Sale") as Node3D).hide()
	bought.emit()
	message.emit("%s gehört jetzt dir! Bett, Ofen und Truhe inklusive." % info["name"])
	progress_worth_saving.emit()


func enter(key: String, door: Vector3, turn: float) -> void:
	leave()
	inside = key
	_way_out = door
	_out_turn = turn
	var kind: String
	match key.get_slice("/", 0):
		"house":
			kind = houses()[key.get_slice("/", 1)]["room"]
		"finds":
			kind = FindsWorld.data()[key.get_slice("/", 1)]["room"]
		"biz":
			kind = Business.data()[key.get_slice("/", 1)]["room"]
		_:
			kind = rooms()["doors"][key]
	var info: Dictionary = rooms()["rooms"][kind]
	_build(info)
	if key.begins_with("house/"):
		_add_home(key.get_slice("/", 1), info)
	elif key.begins_with("biz/"):
		_add_business(key.get_slice("/", 1), info)
	else:
		_add_people(key, info)
		_add_service(info)
	if key.begins_with("finds/"):
		_add_loot(key.get_slice("/", 1), info)
	_region.set_indoors(true)
	if info.has("tunnel"):
		_region.daylight.set_underground(true)
	var size: Array = info["size"]
	var player := _region.player
	player.global_position = _room.position + Vector3(0, 0.05, size[1] / 2.0 - 1.9)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.model.rotation.y = PI
	_region.camera_rig.yaw = 0.0
	_region.camera_rig.pitch = -0.12
	_region.camera_rig.snap()


func leave() -> void:
	if inside.is_empty():
		return
	inside = ""
	_region.set_indoors(false)
	_room.queue_free()
	_room = null
	_people.clear()
	_day_lights.clear()
	_hand = null
	interactables.assign(_doors)
	_region.travel_to_point(_way_out.x, _way_out.z)
	_region.player.model.rotation.y = _out_turn
	_region.camera_rig.yaw = _out_turn + PI


func _pass(action: Callable) -> void:
	if _busy or _region.player.horse or _region.player.canoe or _region.player.sled:
		return
	_busy = true
	fade.call(func() -> void:
		action.call()
		_busy = false)


## Von außen: durch eine Tür in einen Raum gehen.
func pass_through(key: String, door: Vector3, turn: float) -> void:
	_pass(enter.bind(key, door, turn))


## Handlungen an der Tür eines Hauses in der Siedlung.
func _town_options(town: Town, id: String, key: String) -> Array[Dictionary]:
	var is_open: bool = rooms()["always"].has(rooms()["doors"][key])
	var hour := _state.clock.hour()
	if not is_open:
		for resident: Resident in town.residents.values():
			if resident.info["spots"][resident.spot_name]["at"] == id and resident.spot_name != "home":
				is_open = true
	if not is_open and hour > 7.5 and hour < 19.0:
		is_open = true
	if not is_open:
		return [{"text": "Geschlossen", "call": func() -> void: pass, "enabled": false, "note": "Morgens ist wieder jemand da."}]
	var node := town.building(id)
	return [{"text": "Hineingehen", "call": _pass.bind(enter.bind(key, town.exit_of(id), node.global_rotation.y))}]


func _add_house(id: String) -> void:
	var info: Dictionary = houses()[id]
	var half := Vector2(info["half"][0], info["half"][1])
	var turn := deg_to_rad(info["turn"])
	var top := -INF
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		var spot := Vector2(info["x"], info["z"]) + (corner * half).rotated(-turn)
		top = maxf(top, _region.data.height_at(spot.x, spot.y))
	var node := Node3D.new()
	node.name = id
	node.position = Vector3(info["x"], top + 0.05, info["z"])
	node.rotation.y = turn
	add_child(node)
	Props.spawn(info["model"], node, Vector3.ZERO, 0.0, info.get("paint", ""))
	if info.get("woodpile", true):
		Props.spawn("woodpile", node, Vector3(half.x + 0.9, 0, -0.4), PI / 2.0)
	for part: Array in info.get("blocks", []):
		Props.block(node, Vector3(part[0], part[1], part[2]), Vector3(part[3], part[4], part[5]))
	Props.block(node, Vector3(0, info["height"] / 2.0 - 0.3, 0), Vector3(half.x * 2, info["height"] + 0.6, half.y * 2))
	var porch: float = info.get("porch", 1.95 if info["model"] == "log_house" else 0.75)
	var high: float = info.get("floor", 0.18 if info["model"] == "log_house" else 0.07)
	var width: float = info.get("width", half.x * 2)
	var side: float = info.get("side", 0.0)
	Props.block(node, Vector3(side, high - 0.5, half.y + porch / 2.0), Vector3(width, 1.0, porch))
	var slope := atan2(high + 0.12, 1.1)
	Props.block(node, Vector3(side, high - 0.5 * cos(slope) - 0.5 * (high + 0.12), half.y + porch + 0.45), Vector3(width, 1.0, 1.25), Vector3(slope, 0, 0))
	var sale := Node3D.new()
	sale.name = "Sale"
	sale.position = Vector3(-half.x - 0.6, 0, half.y + porch + 1.0)
	node.add_child(sale)
	Props.spawn("claim_post", sale)
	var label := Label3D.new()
	label.text = "ZU VERKAUFEN\n%s" % Market.money(info["cents"])
	label.font_size = 52
	label.pixel_size = 0.004
	label.modulate = Color(0.95, 0.88, 0.70)
	label.outline_size = 12
	label.position = Vector3(0, 1.9, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.visibility_range_end = 60.0
	sale.add_child(label)
	sale.visible = not owns(_state, id)
	if info.has("chimney"):
		Smoke.add(node, Vector3(info["chimney"][0], info["chimney"][1], info["chimney"][2]))
	elif info["model"] == "cabin":
		Smoke.add(node, Vector3(1.2, 4.0, -0.8))
	else:
		Smoke.add(node, Vector3(2.2, 5.4, -1.2))
	var door := node.to_global(Vector3(info["door"], 0, half.y + 0.8))
	_doors.append(Interactable.new(door, 2.3, _house_options.bind(id, node.to_global(Vector3(info["door"], 0, half.y + porch + 1.3)), turn)))


func _house_options(id: String, out: Vector3, turn: float) -> Array[Dictionary]:
	var info: Dictionary = houses()[id]
	var go := _pass.bind(enter.bind("house/" + id, out, turn))
	if owns(_state, id):
		return [{"text": "Nach Hause gehen", "call": go}]
	var can: bool = _state.cents >= info["cents"]
	return [{"text": "%s kaufen (%s)" % [info["name"], Market.money(info["cents"])], "call": buy.bind(id), "enabled": can,
		"note": info["text"] if can else "%s Dir fehlen noch %s." % [info["text"], Market.money(int(info["cents"]) - _state.cents)]},
		{"text": "Erst einmal ansehen", "call": go}]


func _add_home(id: String, info: Dictionary) -> void:
	var mine := owns(_state, id)
	for entry: Array in [["bed", "Schlafen", func() -> void: sleep_requested.emit()], ["stove", "Kochen und essen", func() -> void: meal_requested.emit()],
			["chest", "Truhe öffnen", func() -> void: chest_requested.emit(id)]]:
		var at: Array = info[entry[0]]
		_offer(Vector3(at[0], 0, at[1]), 1.5, func() -> Array[Dictionary]:
			return [{"text": entry[1], "call": entry[2], "enabled": owns(_state, id), "note": "" if owns(_state, id) else "Das geht erst, wenn das Haus dir gehört."}])
	var fine: Dictionary = info.get("luxury", {})
	for thing: String in fine:
		if Luxury.has(_state, thing):
			for part: Array in fine[thing]["things"]:
				Furniture.add(_room, part)
			if fine[thing].has("use"):
				_offer(Vector3(fine[thing]["use"][0], 0, fine[thing]["use"][1]), 1.3, func() -> Array[Dictionary]:
					return [{"text": fine[thing]["text"], "call": func() -> void: luxury_used.emit(thing)}])
	if not mine:
		message.emit("%s: %s" % [houses()[id]["name"], Market.money(houses()[id]["cents"])])


const CREW: Array[Array] = [
	["woman", {"hair": "5a3a22", "head": "cap", "dress": "5c6b74", "shirt": "e2dcd0", "vest": "4c5a62", "hat": "d8d2c6"}],
	["man_dark", {"hair": "1a1410", "beard": 0.4, "head": "none", "shirt": "e6e0d4", "vest": "3a3440", "trousers": "3c3a40"}],
	["man_heavy", {"hair": "6a4426", "beard": 0.8, "head": "none", "shirt": "d4cdbf", "vest": "6b4a34", "trousers": "5a5650"}],
	["player", {"hair": "8a5f34", "beard": 0.1, "head": "none", "shirt": "efe9dc", "vest": "2f3c4a", "trousers": "44464c"}],
	["woman_old", {"hair": "b0a89c", "head": "cap", "dress": "6e5a66", "shirt": "ddd5c8", "vest": "5b4854", "hat": "c8bfb4"}]]
const PATRONS: Array[Array] = [
	["man_old", {"hair": "a8a094", "beard": 0.9, "head": "hat", "hat": "4a3c2e", "wear_coat": true, "coat": "55483a"}],
	["player", {"hair": "3a2818", "beard": 0.6, "head": "cap", "hat": "5a4636", "wear_coat": true, "coat": "445060"}],
	["woman", {"hair": "9a6a3a", "head": "hat", "hat": "5a3440", "dress": "70505a", "wear_coat": true, "coat": "6a3a48"}],
	["man_dark", {"hair": "181210", "beard": 0.7, "head": "hat", "hat": "2c2622", "wear_coat": true, "coat": "4c4438"}],
	["man_heavy", {"hair": "7a4a28", "beard": 1.0, "head": "cap", "hat": "3c4038", "wear_coat": true, "coat": "5c5040"}],
	["woman_old", {"hair": "c4bcb0", "head": "hat", "hat": "3a3a44", "dress": "585a66", "wear_coat": true, "coat": "4a4c58"}]]


## Eigenes Geschäft von innen: So viele Leute arbeiten hier wirklich, und Gäste kommen nur zu den Öffnungszeiten.
func _add_business(id: String, info: Dictionary) -> void:
	var shop := _state.business.at(id)
	if not shop.owned:
		message.emit("%s: %s. Alles ist eingerichtet, es fehlt nur jemand mit Geld." % [shop.info()["name"], Market.money(shop.info()["cents"])])
		return
	var hour := _state.clock.hour()
	var is_open := hour >= Business.OPEN and hour < Business.CLOSE
	if is_open:
		for i in mini(shop.staff, (info["crew"] as Array).size()):
			var at: Array = info["crew"][i]
			var model := _person(CREW[i][0], CREW[i][1], at)
			if at.size() > 4:
				model.position.y = at[4]
		var full := clampf(minf(shop.demand(), shop.service()) / (float(shop.info()["guests"]) * 1.2), 0.0, 1.0) if shop.stock >= 1.0 else 0.0
		for i in roundi((info["patrons"] as Array).size() * full):
			var look: Array = PATRONS[(i + absi(hash(id)) % 6) % PATRONS.size()]
			var guest := _person(look[0], look[1], info["patrons"][i])
			_offer(guest.position, 1.7, func() -> Array[Dictionary]:
				return [{"text": "Mit dem Gast reden", "call": func() -> void:
					message.emit("„%s“" % shop.info()["lines"][_line % (shop.info()["lines"] as Array).size()])
					_line += 1}])
	var desk: Array = info["desk"]
	_offer(Vector3(desk[0], 0, desk[1]), 1.7, func() -> Array[Dictionary]:
		var now := _state.clock.hour()
		var working := now >= Business.OPEN and now <= Business.CLOSE - 4
		return [{"text": "Geschäft führen", "call": func() -> void: books_requested.emit(id)},
			{"text": "Vier Stunden selbst mit anpacken", "call": func() -> void: help_requested.emit(id), "enabled": working and shop.stock >= 1.0,
				"note": "Du schaffst so viel wie zwei Angestellte." if working and shop.stock >= 1.0 else "Das Lager ist leer." if working else "Geht zwischen 8 und 18 Uhr."}])
	if info.get("service", "") == "room_free":
		_offer(Vector3(info["bed"][0], 0, info["bed"][1]), 1.5, func() -> Array[Dictionary]:
			return [{"text": "Im eigenen Hotel schlafen", "call": func() -> void: sleep_requested.emit()}])
	elif info.get("service", "") == "drink_free":
		_offer(Vector3(-4.6, 0, -2.5), 1.4, func() -> Array[Dictionary]:
			return [{"text": "Grog aufs Haus", "call": _drink.bind(0)}])


func _add_service(info: Dictionary) -> void:
	match info.get("service", ""):
		"drink":
			_offer(Vector3(-3.6, 0, -2.3), 1.9, func() -> Array[Dictionary]:
				return [{"text": "Heißer Grog (%s)" % Market.money(DRINK_CENTS), "call": _drink, "enabled": _state.cents >= DRINK_CENTS, "note": "Wärmt von innen. Mehr verspricht niemand."}])
		"room":
			_offer(Vector3(info["things"].filter(func(t: Array) -> bool: return t[0] == "bed")[0][1], 0, -1.6), 1.8, func() -> Array[Dictionary]:
				return [{"text": "Hier übernachten (%s)" % Market.money(Game.ROOM_CENTS), "call": func() -> void: room_requested.emit(), "enabled": _state.cents >= Game.ROOM_CENTS, "note": "Warm, trocken und ein richtiges Bett."}])


func _drink(cents := DRINK_CENTS) -> void:
	_state.cents -= cents
	_state.vitals.warmth = minf(100.0, _state.vitals.warmth + 25.0)
	_state.changed.emit()
	message.emit(["Heiß, süß und stärker als gedacht.", "Jemand prostet dir zu. Du kennst ihn nicht. Jetzt schon.", "Der zweite Schluck schmeckt besser als der erste."][_line % 3])
	_line += 1


func _ruin_options(id: String) -> Array[Dictionary]:
	var info: Dictionary = FindsWorld.data()[id]
	var is_mine: bool = info.has("mine")
	var ready := not is_mine or _state.backpack.has("lantern")
	return [{"text": "In die Mine gehen" if is_mine else "Hineingehen", "enabled": ready, "note": "" if ready else "Stockfinster. Ohne Laterne hat das keinen Sinn.",
		"call": _pass.bind(enter.bind("finds/" + id, _finds.door(id, 1.0), _finds.get_node(id).global_rotation.y))}]


## Was es in verlassenen Räumen zu holen gibt.
func _add_loot(id: String, info: Dictionary) -> void:
	_offer(Vector3(info["search"][0], 0, info["search"][1]), 1.9, _finds.options.bind(id))
	for i in (info.get("veins", []) as Array).size():
		var flag := "vein_%s_%d" % [id, i]
		if _state.flags.has(flag):
			continue
		var at: Array = info["veins"][i]
		var node := Props.spawn("quartz", _room, Vector3(at[0], 1.05, at[1]), deg_to_rad(at[2]))
		var before := Vector3(at[0], 0, at[1]) + Vector3(sin(node.rotation.y), 0, cos(node.rotation.y)) * 0.7
		_offer(before, 1.7, func() -> Array[Dictionary]:
			if _state.flags.has(flag):
				return []
			var ready := _state.backpack.has("pickaxe")
			return [{"text": "Quarzader aufschlagen", "call": func() -> void: strike.call(node.global_position, break_vein.bind(id, i, node)), "enabled": ready,
				"note": "Im Quarz glitzert Gold." if ready else "Im Quarz glitzert Gold. Dafür brauchst du eine Spitzhacke."}])


func break_vein(id: String, i: int, node: Node3D) -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = _state.gold_seed * 37 + hash(id) + i
	var grams := chance.randf_range(2.5, 5.0) * GoldField.ABUNDANCE
	_state.flags["vein_%s_%d" % [id, i]] = "done"
	node.hide()
	_state.add_gold(grams)
	_state.changed.emit()
	gold_struck.emit(grams)
	message.emit("Der Quarz bricht auf: %s Gold!" % Market.weight(grams))
	progress_worth_saving.emit()


## Wer laut Tagesablauf gerade hier ist, steht drinnen. Dazu kommen namenlose Gäste.
func _add_people(key: String, info: Dictionary) -> void:
	var id := key.get_slice("/", 1)
	var seats: Array = info.get("seats", []).duplicate()
	for town: Town in _region.towns():
		if town.file.get_file().get_basename() != key.get_slice("/", 0):
			continue
		for resident: Resident in town.residents.values():
			if resident.info["spots"][resident.spot_name]["at"] != id:
				continue
			var is_owner: bool = resident.info["spots"].get("work", {}).get("at", "") == id
			var at: Array = info["owner"] + ["stand"] if is_owner or seats.is_empty() else seats.pop_front()
			var model := _person(resident.info["kind"], resident.info["look"], at)
			_offer(model.position, 2.4, func() -> Array[Dictionary]:
				return [{"text": "Mit %s sprechen" % resident.info["name"], "call": func() -> void: talk_requested.emit(resident, model)}])
	for guest: Dictionary in info.get("guests", []):
		var model := _person(guest["kind"], guest["look"], guest["at"])
		_offer(model.position, 1.9, func() -> Array[Dictionary]:
			return [{"text": "Ansprechen", "call": func() -> void:
				message.emit("„%s“" % guest["lines"][_line % (guest["lines"] as Array).size()])
				_line += 1}])


func _person(kind: String, look: Dictionary, at: Array) -> PlayerModel:
	var model := PlayerModel.new()
	model.kind = kind
	model.look = look
	_room.add_child(model)
	model.position = Vector3(at[0], 0, at[1])
	model.rotation.y = deg_to_rad(at[2])
	model.set_pose(at[3])
	if at[3] != "sit":
		Props.block(_room, model.position + Vector3.UP * 0.9, Vector3(0.45, 1.8, 0.45))
	for i in 40:
		model.advance(0.0, 0.05)
	_people.append(model)
	return model


func _offer(at: Vector3, radius: float, options: Callable) -> void:
	interactables.append(Interactable.new(_room.position + at, radius, options))


func _build(info: Dictionary) -> void:
	var wide: float = info["size"][0]
	var deep: float = info["size"][1]
	var high: float = info.get("height", 3.1)
	_room = Node3D.new()
	add_child(_room)
	_room.global_position = Vector3(_way_out.x, DEPTH, _way_out.z)
	interactables.clear()
	if info.has("tunnel"):
		_build_tunnel(info)
		return
	var wall: String = info["wall"]
	Furniture.box(_room, Vector3(0, -0.1, 0), Vector3(wide, 0.2, deep), info["floor"])
	Furniture.box(_room, Vector3(0, high + 0.05, 0), Vector3(wide, 0.1, deep), "Planks")
	for i in int(deep / 1.9):
		Furniture.box(_room, Vector3(0, high - 0.08, -deep / 2.0 + 1.0 + i * 1.9), Vector3(wide, 0.18, 0.16), "Wood")
	for side: float in [-1.0, 1.0]:
		_wall(Vector3(side * (wide / 2.0 + 0.06), high / 2.0, 0), Vector3(0.12, high, deep), wall)
		_wall(Vector3(0, high / 2.0, side * (deep / 2.0 + 0.06)), Vector3(wide + 0.24, high, 0.12), wall)
		Furniture.box(_room, Vector3(side * (wide / 2.0 - 0.02), 0.09, 0), Vector3(0.04, 0.18, deep), "Wood")
		Furniture.box(_room, Vector3(0, 0.09, side * (deep / 2.0 - 0.02)), Vector3(wide, 0.18, 0.04), "Wood")
		if info.get("windows", true):
			_window(Vector3(side * (wide * 0.32), 1.65, deep / 2.0 - 0.01), PI)
	if wall == "Wood":
		# Blockhaus: runde Stämme statt glatter Wand
		for side: float in [-1.0, 1.0]:
			for i in int(high / 0.28):
				_log(Vector3(side * wide / 2.0, 0.14 + i * 0.28, 0), deep, true)
				if side < 0.0:
					_log(Vector3(0, 0.14 + i * 0.28, -deep / 2.0), wide, false)
	Props.block(_room, Vector3(0, -0.5, 0), Vector3(wide + 2, 1.0, deep + 2))
	Props.block(_room, Vector3(0, high + 0.5, 0), Vector3(wide + 2, 1.0, deep + 2))
	# Tür in der Mitte der Vorderwand
	Furniture.box(_room, Vector3(0, 1.05, deep / 2.0 - 0.02), Vector3(1.0, 2.1, 0.06), "Planks")
	for x: float in [-0.56, 0.56]:
		Furniture.box(_room, Vector3(x, 1.08, deep / 2.0 - 0.04), Vector3(0.1, 2.16, 0.1), "Wood")
	Furniture.box(_room, Vector3(0, 2.18, deep / 2.0 - 0.04), Vector3(1.22, 0.1, 0.1), "Wood")
	Furniture.box(_room, Vector3(0.38, 1.0, deep / 2.0 - 0.08), Vector3(0.05, 0.12, 0.06), "Metal")
	_offer(Vector3(0, 0, deep / 2.0 - 0.6), 1.6, func() -> Array[Dictionary]:
		return [{"text": "Hinausgehen", "call": _pass.bind(leave)}])
	for thing: Array in info["things"]:
		Furniture.add(_room, thing, info.get("cold", false))
	for at: Array in info["lamps"]:
		_lamp(Vector3(at[0], high - 0.65, at[1]))
	Props.merge(_room, 1000.0)
	_show_day()


## Alte Mine: Fels statt Wände, Licht nur vom Eingang und aus der eigenen Laterne.
func _build_tunnel(info: Dictionary) -> void:
	var deep: float = info["size"][1]
	Tunnel.build(_room, info["tunnel"], hash(inside))
	Props.block(_room, Vector3(0, -0.5, 0), Vector3(60, 0.98, 60))
	Props.block(_room, Vector3(0, 1.2, deep / 2.0 - 0.1), Vector3(5, 4, 0.3))
	for thing: Array in info["things"]:
		Furniture.add(_room, thing, true)
	var day := OmniLight3D.new()
	day.light_color = Color(0.75, 0.85, 1.0)
	day.omni_range = 7.0
	day.light_energy = 1.6
	day.position = Vector3(0, 1.6, deep / 2.0 - 0.8)
	_room.add_child(day)
	_hand = OmniLight3D.new()
	_hand.light_color = Color(1.0, 0.76, 0.46)
	_hand.light_energy = 2.6
	_hand.omni_range = 11.0
	_hand.omni_attenuation = 0.8
	_room.add_child(_hand)
	_offer(Vector3(0, 0, deep / 2.0 - 0.8), 1.8, func() -> Array[Dictionary]:
		return [{"text": "Ins Freie gehen", "call": _pass.bind(leave)}])
	Props.merge(_room, 1000.0)


func _wall(center: Vector3, size: Vector3, kind: String) -> void:
	Furniture.box(_room, center, size, kind)
	Props.block(_room, center, size + Vector3(0.2, 0, 0.2))


func _log(center: Vector3, length: float, along_z: bool) -> void:
	var part := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.15
	shape.bottom_radius = 0.15
	shape.height = length
	shape.radial_segments = 8
	shape.rings = 1
	part.mesh = shape
	part.set_surface_override_material(0, Props.material("Wood"))
	part.position = center
	part.rotation = Vector3(PI / 2.0, 0, 0) if along_z else Vector3(0, 0, PI / 2.0)
	_room.add_child(part)


func _window(center: Vector3, turn: float) -> void:
	var node := Node3D.new()
	node.position = center
	node.rotation.y = turn
	_room.add_child(node)
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.95, 1.05)
	pane.mesh = quad
	pane.set_surface_override_material(0, _panes)
	pane.position.z = 0.02
	node.add_child(pane)
	for x: float in [-0.5, 0.0, 0.5]:
		Furniture.box(node, Vector3(x, 0, 0.04), Vector3(0.09 if x != 0.0 else 0.04, 1.16, 0.06), "Wood")
	for y: float in [-0.56, 0.0, 0.56]:
		Furniture.box(node, Vector3(0, y, 0.04), Vector3(1.1, 0.09 if y != 0.0 else 0.04, 0.06), "Wood")
	var light := OmniLight3D.new()
	light.omni_range = 6.0
	light.position = center + Vector3(0, 0.1, -0.8)
	_room.add_child(light)
	_day_lights.append(light)


func _lamp(at: Vector3) -> void:
	Props.spawn("lantern", _room, at + Vector3.DOWN * 0.1)
	Furniture.box(_room, at + Vector3.UP * 0.45, Vector3(0.015, 0.5, 0.015), "Metal")
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.74, 0.44)
	light.light_energy = 1.25
	light.omni_range = 7.5
	light.omni_attenuation = 0.9
	light.position = at + Vector3.DOWN * 0.25
	light.add_to_group("flicker")
	_room.add_child(light)


## Was vor dem Fenster zu sehen ist: helles Schneelicht, Abendrot oder Nacht.
func _show_day() -> void:
	var sun := clampf(_state.clock.sun() * 3.0 + 0.25, 0.0, 1.0)
	_panes.albedo_color = Color(0.025, 0.035, 0.07).lerp(Color(0.80, 0.88, 0.97), sun)
	for light in _day_lights:
		light.light_color = Color(0.72, 0.84, 1.0)
		light.light_energy = 1.1 * sun
		light.visible = sun > 0.03


func _process(delta: float) -> void:
	if _state == null:
		return
	var here := _region.player.global_position
	if inside.is_empty():
		for id: String in houses():
			var info: Dictionary = houses()[id]
			if info["region"] != _region.id:
				continue
			var near := Vector2(here.x - info["x"], here.z - info["z"]).length()
			(get_node(id) as Node3D).visible = not _region.underground and near < 650.0
			if near < 60.0 and not _state.flags.has("seen_house_" + id):
				_state.flags["seen_house_" + id] = "yes"
				if not owns(_state, id):
					message.emit("%s steht zum Verkauf." % info["name"])
		return
	for id: String in houses():
		if has_node(id):
			(get_node(id) as Node3D).visible = false
	_time += delta
	if _hand:
		_hand.global_position = here + _region.player.model.global_basis.z.normalized() * 0.5 + Vector3.UP * 1.5
	_show_day()
	for light: OmniLight3D in get_tree().get_nodes_in_group("flicker"):
		light.light_energy = 1.25 + 0.10 * sin(_time * 9.0 + light.position.x * 5.0) + 0.06 * sin(_time * 23.0 + light.position.z)
	for model in _people:
		var way := here - model.global_position
		var angle := wrapf(atan2(way.x, way.z) - model.global_rotation.y, -PI, PI)
		model.head_turn = lerpf(model.head_turn, clampf(angle, -1.0, 1.0) if way.length() < 4.0 and absf(angle) < 1.9 else 0.0, 1.0 - exp(-4.0 * delta))
		model.advance(0.0, delta)
