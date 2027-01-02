class_name Town
extends Node3D
## Dawson City: baut Häuser, Straßendinge und Licht nach data/town/dawson.json und lässt die Bewohner ihren Tag leben.

signal talk_requested(resident: Resident)
signal service_requested(building: String)
signal hammered(place: Vector3)

const FILE := "res://data/town/dawson.json"
const PEOPLE := "res://data/npcs/residents.json"
const STREET_HALF := 8.0

## Plan und Bewohner dieser Siedlung.
var file := FILE
var people_file := PEOPLE
var residents := {}
## Feuer der Bewohner. Sie brennen immer und wärmen auch Gäste.
var fires: Array[Campfire] = []
var interactables: Array[Interactable] = []
var state: GameState

var _region: CreekRegion
var _plan := {}
var _places := {}
var _floors: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _room_doors := {}


func build(region: CreekRegion) -> void:
	_region = region
	_plan = JSON.parse_string(FileAccess.get_file_as_string(file))
	for item: Dictionary in _plan["buildings"]:
		_add_building(item)
	for item: Dictionary in _plan["props"]:
		_add_prop(item)
	if _plan.has("fence"):
		_add_fence(_plan["fence"])
	for item: Dictionary in _plan["camp"]:
		var tent := Props.spawn("tent", self, Vector3(item["x"], _ground(item["x"], item["z"]) + 0.15, item["z"]), deg_to_rad(item["turn"]))
		tent.name = "Tent"
		Props.block(self, tent.position + Vector3.UP * 0.7, Vector3(1.5, 1.4, 2.0), tent.rotation)
	Props.merge(self, 45.0)


## Erst jetzt ziehen die Bewohner ein: Sie brauchen die Uhrzeit des Spielstands.
func populate(new_state: GameState) -> void:
	state = new_state
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(people_file))
	for id: String in people:
		var resident := Resident.new()
		add_child(resident)
		resident.setup(self, id, people[id])
		resident.snap(state.clock.hours)
		residents[id] = resident
		interactables.append(resident.interactable)


func hours() -> float:
	return state.clock.hours


func player() -> Player:
	return _region.player


## Weltkoordinaten zu einem Ort wie {"at": "saloon", "side": 1.0, "out": 1.2, "turn": 0, "pose": "stand"}
## oder frei auf dem Platz: {"at": "", "x": 12.0, "z": 8.0, "turn": 90, "pose": "stand"}.
func resolve(spot: Dictionary) -> Dictionary:
	if spot.has("x"):
		var free := Vector3(spot["x"], 0, spot["z"])
		free.y = floor_at(free)
		return {"position": free, "facing": wrapf(deg_to_rad(spot["turn"]), -PI, PI), "pose": spot["pose"], "node": self, "exit": free}
	var place: Dictionary = _places[spot["at"]]
	var node: Node3D = place["node"]
	var at := node.to_global(Vector3(spot["side"], 0, place["model"]["half_z"] + spot["out"]))
	at.y = floor_at(at)
	return {
		"position": at, "facing": wrapf(node.rotation.y + deg_to_rad(spot["turn"]), -PI, PI), "pose": spot["pose"], "node": node,
		"exit": node.to_global(Vector3(spot["side"], 0, place["model"]["half_z"] + maxf(spot["out"], place["model"]["porch"]) + 1.6)),
	}


## Weg über die Straße: hinaus, auf der eigenen Spur entlang, zum Ziel.
func route(from: Vector3, old: Dictionary, to: Dictionary, lane: float) -> Array[Vector3]:
	var path: Array[Vector3] = []
	var start: Vector3 = old["exit"]
	var goal: Vector3 = to["exit"]
	if from.distance_to(to["position"]) > 6.0:
		path.append(start)
		if _plan.get("free", false):
			# Einsiedler haben keine Straße.
			pass
		elif _plan.has("street_x"):
			var x: float = _plan["street_x"] + lane * 0.4
			path.append(Vector3(x, 0, start.z))
			path.append(Vector3(x, 0, goal.z))
		else:
			var z: float = _plan["street_z"] + lane
			path.append(Vector3(start.x, 0, z))
			path.append(Vector3(goal.x, 0, z))
		path.append(goal)
	path.append(to["position"])
	return path


## Boden, auf dem Bewohner gehen: Schnee oder Gehsteig.
func floor_at(at: Vector3) -> float:
	var ground := _region.data.height_at(at.x, at.z) + _region.terrain.snow_depth_at(at.x, at.z) * 0.6
	for entry in _floors:
		var local: Vector3 = (entry["node"] as Node3D).to_local(at)
		if absf(local.x) < entry["half_x"] and local.z > entry["from"] and local.z < entry["to"]:
			return maxf(ground, (entry["node"] as Node3D).global_position.y + entry["y"])
	return ground


## Einzelne Häuser mit Namen, für die Karte.
func labels() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in _plan["buildings"]:
		if item.has("label"):
			result.append({"name": item["label"], "x": item["x"], "z": item["z"]})
	return result


## Abends brennen die Laternen.
func set_dusk(amount: float) -> void:
	for light in _lights:
		light.visible = amount > 0.02
		light.light_energy = 1.7 * amount


func building(id: String) -> Node3D:
	return _places[id]["node"]


func building_ids() -> Array:
	return _places.keys()


## Vor der Tür eines Hauses. Sie sitzt nicht bei jedem Modell in der Mitte.
func door_of(id: String) -> Vector3:
	var model: String = _places[id]["kind"]
	var node: Node3D = _places[id]["node"]
	if _places[id]["model"].has("door"):
		var at: Array = _places[id]["model"]["door"]
		return node.to_global(Vector3(at[0], at[1], at[2]))
	return node.to_global(Vector3({"office": -1.1, "cabin": -0.75}.get(model, 0.0), 0, _places[id]["model"]["half_z"] + 0.9))


## Wohin man beim Hinausgehen tritt.
func exit_of(id: String) -> Vector3:
	var node: Node3D = _places[id]["node"]
	if _places[id]["model"].has("exit"):
		var at: Array = _places[id]["model"]["exit"]
		return node.to_global(Vector3(at[0], at[1], at[2]))
	return door_of(id) + node.global_basis.z * 1.2


## Dieses Haus kann man betreten. `options` liefert die Handlungen an der Tür.
func add_room(id: String, options: Callable) -> void:
	_room_doors[id] = options
	if not _places[id].get("has_door", false):
		_places[id]["has_door"] = true
		interactables.append(Interactable.new(door_of(id), 1.9, func() -> Array[Dictionary]: return _door_options(id)))


## Schriftzug auf dem Schild über der Tür.
func add_sign(id: String, text: String, high := NAN) -> Label3D:
	var model: Dictionary = _places[id]["model"]
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = minf(0.0075, model["half_x"] * 1.5 / maxf(1.0, text.length() * 42.0))
	label.modulate = Color(0.93, 0.86, 0.68)
	label.outline_size = 0
	label.shaded = true
	label.position = Vector3(0, model.get("sign_y", 0.0) if is_nan(high) else high,
		model["half_z"] + model.get("sign_z", 0.175 if _places[id]["kind"] in ["store", "saloon", "office", "grand_hotel"] else 0.075))
	label.visibility_range_end = 130.0
	(_places[id]["node"] as Node3D).add_child(label)
	return label


func add_smoke(id: String) -> Node3D:
	var at: Array = _places[id]["model"]["chimney"]
	return Smoke.add(_places[id]["node"], Vector3(at[0], at[1], at[2]))


func _ground(x: float, z: float) -> float:
	return _region.data.height_at(x, z)


func _add_building(item: Dictionary) -> void:
	var model: Dictionary = _plan["models"][item["model"]]
	if model.get("bare", false):
		# Nur ein Ort, das Modell steht schon woanders, etwa ein Schiff.
		var anchor := Node3D.new()
		anchor.name = String(item["id"]).to_pascal_case()
		anchor.position = Vector3(item["x"], _ground(item["x"], item["z"]), item["z"])
		anchor.rotation.y = deg_to_rad(item.get("turn", 0.0))
		add_child(anchor)
		_places[item["id"]] = {"node": anchor, "model": model, "kind": item["model"]}
		return
	var half := Vector2(model["half_x"], model["half_z"])
	var out: float = _plan.get("street_half", STREET_HALF) + model["porch"] + half.y
	var node := Node3D.new()
	node.name = String(item["id"]).to_pascal_case()
	var x: float = item.get("x", 0.0)
	var z: float = item.get("z", _plan.get("street_z", 0.0))
	match item["side"]:
		"free":
			node.rotation.y = deg_to_rad(item["turn"])
		"north":
			z -= out
		"south":
			z += out
			node.rotation.y = PI
		"east":
			if not item.has("x"):
				x = _plan["street_x"] + out
			node.rotation.y = -PI / 2.0
		"west":
			x = _plan["street_x"] - out
			node.rotation.y = PI / 2.0
	var top := -INF
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var spot := Vector2(x, z) + (corner * half).rotated(-node.rotation.y)
		top = maxf(top, _ground(spot.x, spot.y))
	node.position = Vector3(x, top + 0.04, z)
	add_child(node)
	_places[item["id"]] = {"node": node, "model": model, "kind": item["model"]}
	Props.spawn(item["model"], node, Vector3.ZERO, 0.0, item.get("paint", ""))
	if model.has("open"):
		Props.block(node, Vector3(0, 1.5, -half.y), Vector3(half.x * 2, 3.0, 0.3))
		for wall: float in [-half.x, half.x]:
			Props.block(node, Vector3(wall, 1.5, -0.4), Vector3(0.25, 3.0, half.y * 2 - 0.8))
		Props.block(node, Vector3(-1.9, 0.5, -1.7), Vector3(1.7, 1.0, 1.3))
		Props.block(node, Vector3(0.4, 0.45, -0.3), Vector3(0.6, 0.9, 0.5))
		var glow := _lamp(node, Vector3(-1.9, 1.6, -1.2), 6.0)
		glow.light_color = Color(1.0, 0.42, 0.14)
	elif model.has("blocks"):
		for part: Array in model["blocks"]:
			Props.block(node, Vector3(part[0], part[1], part[2]), Vector3(part[3], part[4], part[5]))
	else:
		Props.block(node, Vector3(0, model["height"] / 2.0 - 0.3, 0), Vector3(half.x * 2, model["height"] + 0.6, half.y * 2))
	if model["porch"] > 0.0:
		var porch: float = model["porch"]
		var floor_y: float = model["floor"]
		var width := 3.2 if item["model"] == "church" else (1.4 if item["model"] == "cabin" else half.x * 2)
		var side := -0.75 if item["model"] == "cabin" else 0.0
		Props.block(node, Vector3(side, floor_y - 0.5, half.y + porch / 2), Vector3(width, 1.0, porch))
		# Flache Rampe statt Stufe, damit niemand hängen bleibt.
		var slope := atan2(floor_y + 0.12, 1.1)
		Props.block(node, Vector3(side, floor_y - 0.5 * cos(slope) - 0.5 * (floor_y + 0.12), half.y + porch + 0.45), Vector3(width, 1.0, 1.25), Vector3(slope, 0, 0))
		_floors.append({"node": node, "half_x": width / 2 if side == 0.0 else 2.2, "from": half.y - 0.2, "to": half.y + porch + 0.1, "y": floor_y})
	for i in int(model.get("posts", 0)):
		var post: float = -half.x + 0.12 + i * (2.0 * half.x - 0.24) / (model["posts"] - 1)
		Props.block(node, Vector3(post, 1.4, half.y + model["porch"] - 0.12), Vector3(0.13, 2.8, 0.13))
	if item.has("sign"):
		add_sign(item["id"], item["sign"], item.get("sign_y", model.get("sign_y", 0.0)))
	if model.has("chimney") and not item.get("empty", false):
		add_smoke(item["id"])
	if item["id"] in ["hotel", "saloon", "store", "gold", "doctor", "bakery"]:
		_places[item["id"]]["has_door"] = true
		interactables.append(Interactable.new(door_of(item["id"]), 1.9, func() -> Array[Dictionary]: return _door_options(item["id"])))


func _door_options(id: String) -> Array[Dictionary]:
	var enter: Array[Dictionary] = []
	if _room_doors.has(id):
		enter.assign(_room_doors[id].call())
	if id == "hotel":
		return enter + [{"text": "Zimmer für die Nacht nehmen (%s)" % Market.money(Game.ROOM_CENTS), "call": func() -> void: service_requested.emit("hotel"),
			"enabled": state.cents >= Game.ROOM_CENTS, "note": "Warm, trocken und ein richtiges Bett."}] as Array[Dictionary]
	if not enter.is_empty():
		return enter
	for resident: Resident in residents.values():
		var work: Dictionary = resident.info["spots"].get("work", {})
		if work.get("at", "") == id:
			if resident.spot_name == "work" or not resident.is_inside:
				return []
			return [{"text": "Geschlossen", "call": func() -> void: pass, "enabled": false, "note": "Morgens ist wieder jemand da."}]
	return []


func _add_prop(item: Dictionary) -> void:
	# Ohne "at" stehen die Dinge frei auf dem Platz.
	var node: Node3D = self if item.has("x") else _places[item["at"]]["node"]
	var local := Vector3(item["x"], 0, item["z"]) if item.has("x") else Vector3(item["side"], 0, _places[item["at"]]["model"]["half_z"] + item["out"])
	var at := node.to_global(local)
	local.y = floor_at(at) - node.global_position.y
	var turn := deg_to_rad(item.get("turn", 0.0))
	if item["model"] == "campfire":
		var fire := Campfire.new()
		fire.position = local
		node.add_child(fire)
		fires.append(fire)
	else:
		Props.spawn(item["model"], node, local, turn)
	if item.has("block"):
		var size: Array = item["block"]
		Props.block(node, local + Vector3.UP * size[1] / 2.0, Vector3(size[0], size[1], size[2]), Vector3(0, turn, 0))
	if item.has("light"):
		var hang := Vector3(0.5, 2.15, 0).rotated(Vector3.UP, turn)
		Props.spawn("lantern", node, local + hang)
		_lights.append(_lamp(node, local + hang + Vector3.DOWN * 0.1, 11.0))


## Palisade aus 6 m langen Stücken, die dem Boden folgen. In jedem Tor fehlt ein Stück.
func _add_fence(info: Dictionary) -> void:
	var low := Vector2(info["x"][0], info["z"][0])
	var high := Vector2(info["x"][1], info["z"][1])
	var pieces: Array[Array] = []
	for i in roundi((high.x - low.x) / 6.0):
		var x := low.x + 3.0 + i * 6.0
		pieces.append([x, high.y, 0.0])
		pieces.append([x, low.y, PI])
	for i in roundi((high.y - low.y) / 6.0):
		var z := low.y + 3.0 + i * 6.0
		pieces.append([high.x, z, PI / 2.0])
		pieces.append([low.x, z, -PI / 2.0])
	for piece: Array in pieces:
		var at := Vector3(piece[0], _ground(piece[0], piece[1]), piece[1])
		var sign := ""
		for gate: Array in info["gates"]:
			if absf(at.z - gate[1]) < 1.0 and is_equal_approx(at.x, high.x if gate[0] == "east" else low.x):
				sign = gate[2]
		if sign.is_empty():
			Props.spawn("palisade", self, at, piece[2])
			Props.block(self, at + Vector3.UP * 1.4, Vector3(6.0, 3.6, 0.4), Vector3(0, piece[2], 0))
			continue
		var gate_node := Props.spawn("fort_gate", self, at, piece[2])
		for side: float in [-1.0, 1.0]:
			Props.block(self, gate_node.transform * Vector3(side * 2.45, 1.5, -1.1), Vector3(0.7, 3.4, 2.5), Vector3(0, piece[2], 0))
		var label := Label3D.new()
		label.text = sign
		label.font_size = 64
		label.pixel_size = 0.0052
		label.modulate = Color(0.93, 0.86, 0.68)
		label.outline_size = 0
		label.shaded = true
		label.transform = gate_node.transform * Transform3D(Basis.IDENTITY, Vector3(0, 3.45, 0.17))
		label.visibility_range_end = 130.0
		add_child(label)


func _lamp(node: Node3D, at: Vector3, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = reach
	light.omni_attenuation = 1.2
	light.light_color = Color(1.0, 0.66, 0.34)
	light.light_energy = 1.5
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	light.distance_fade_length = 20.0
	node.add_child(light)
	return light
