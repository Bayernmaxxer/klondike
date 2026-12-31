class_name Town
extends Node3D
## Dawson City: baut Häuser, Straßendinge und Licht nach data/town/dawson.json und lässt die Bewohner ihren Tag leben.

signal talk_requested(resident: Resident)
signal service_requested(building: String)
signal hammered(place: Vector3)

const FILE := "res://data/town/dawson.json"
const PEOPLE := "res://data/npcs/residents.json"
const STREET_HALF := 8.0

var residents := {}
var interactables: Array[Interactable] = []
var state: GameState

var _region: CreekRegion
var _plan := {}
var _places := {}
var _floors: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _smoke_texture := GradientTexture2D.new()


func build(region: CreekRegion) -> void:
	_region = region
	_plan = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	_smoke_texture.width = 32
	_smoke_texture.height = 32
	_smoke_texture.fill = GradientTexture2D.FILL_RADIAL
	_smoke_texture.fill_from = Vector2(0.5, 0.5)
	_smoke_texture.fill_to = Vector2(0.5, 0.0)
	_smoke_texture.gradient = Gradient.new()
	_smoke_texture.gradient.set_color(0, Color.WHITE)
	_smoke_texture.gradient.set_color(1, Color(1, 1, 1, 0))
	for item: Dictionary in _plan["buildings"]:
		_add_building(item)
	for item: Dictionary in _plan["props"]:
		_add_prop(item)
	for item: Dictionary in _plan["camp"]:
		var tent := Props.spawn("tent", self, Vector3(item["x"], _ground(item["x"], item["z"]) + 0.15, item["z"]), deg_to_rad(item["turn"]))
		tent.name = "Tent"
		Props.block(self, tent.position + Vector3.UP * 0.7, Vector3(1.5, 1.4, 2.0), tent.rotation)
	Props.merge(self, 45.0)


## Erst jetzt ziehen die Bewohner ein: Sie brauchen die Uhrzeit des Spielstands.
func populate(new_state: GameState) -> void:
	state = new_state
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PEOPLE))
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


## Weltkoordinaten zu einem Ort wie {"at": "saloon", "side": 1.0, "out": 1.2, "turn": 0, "pose": "stand"}.
func resolve(spot: Dictionary) -> Dictionary:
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
	var z: float = _plan["street_z"] + lane
	var start: Vector3 = old["exit"]
	var goal: Vector3 = to["exit"]
	if from.distance_to(to["position"]) > 6.0:
		path.append(start)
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


## Abends brennen die Laternen.
func set_dusk(amount: float) -> void:
	for light in _lights:
		light.visible = amount > 0.02
		light.light_energy = 1.7 * amount


func building(id: String) -> Node3D:
	return _places[id]["node"]


func _ground(x: float, z: float) -> float:
	return _region.data.height_at(x, z)


func _add_building(item: Dictionary) -> void:
	var model: Dictionary = _plan["models"][item["model"]]
	var half := Vector2(model["half_x"], model["half_z"])
	var out: float = STREET_HALF + model["porch"] + half.y
	var node := Node3D.new()
	node.name = String(item["id"]).to_pascal_case()
	var z: float = _plan["street_z"]
	match item["side"]:
		"north":
			z -= out
		"south":
			z += out
			node.rotation.y = PI
		"east":
			node.rotation.y = -PI / 2.0
	var top := -INF
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var spot := Vector2(item["x"], z) + (corner * half).rotated(-node.rotation.y)
		top = maxf(top, _ground(spot.x, spot.y))
	node.position = Vector3(item["x"], top + 0.04, z)
	add_child(node)
	_places[item["id"]] = {"node": node, "model": model}
	Props.spawn(item["model"], node, Vector3.ZERO, 0.0, item.get("paint", ""))
	if model.has("open"):
		Props.block(node, Vector3(0, 1.5, -half.y), Vector3(half.x * 2, 3.0, 0.3))
		for x: float in [-half.x, half.x]:
			Props.block(node, Vector3(x, 1.5, -0.4), Vector3(0.25, 3.0, half.y * 2 - 0.8))
		Props.block(node, Vector3(-1.9, 0.5, -1.7), Vector3(1.7, 1.0, 1.3))
		Props.block(node, Vector3(0.4, 0.45, -0.3), Vector3(0.6, 0.9, 0.5))
		var glow := _lamp(node, Vector3(-1.9, 1.6, -1.2), 6.0)
		glow.light_color = Color(1.0, 0.42, 0.14)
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
		var x: float = -half.x + 0.12 + i * (2.0 * half.x - 0.24) / (model["posts"] - 1)
		Props.block(node, Vector3(x, 1.4, half.y + model["porch"] - 0.12), Vector3(0.13, 2.8, 0.13))
	if item.has("sign"):
		var label := Label3D.new()
		label.text = item["sign"]
		label.font_size = 64
		label.pixel_size = minf(0.0075, half.x * 1.5 / maxf(1.0, label.text.length() * 42.0))
		label.modulate = Color(0.93, 0.86, 0.68)
		label.outline_size = 0
		label.shaded = true
		label.position = Vector3(0, model["sign_y"], half.y + (0.175 if item["model"] in ["store", "saloon", "office"] else 0.075))
		label.visibility_range_end = 130.0
		node.add_child(label)
	if model.has("chimney"):
		var at: Array = model["chimney"]
		_add_smoke(node, Vector3(at[0], at[1], at[2]))
	if item["id"] in ["hotel", "saloon", "store", "gold", "doctor", "bakery"]:
		var door := node.to_global(Vector3(0.0 if item["model"] != "office" else -1.1, 0, half.y + 0.9))
		interactables.append(Interactable.new(door, 1.9, func() -> Array[Dictionary]: return _door_options(item["id"])))


func _door_options(id: String) -> Array[Dictionary]:
	if id == "hotel":
		return [{"text": "Zimmer für die Nacht nehmen (%s)" % Market.money(Game.ROOM_CENTS), "call": func() -> void: service_requested.emit("hotel"),
			"enabled": state.cents >= Game.ROOM_CENTS, "note": "Warm, trocken und ein richtiges Bett."}]
	for resident: Resident in residents.values():
		var work: Dictionary = resident.info["spots"].get("work", {})
		if work.get("at", "") == id:
			if resident.spot_name == "work" or not resident.is_inside:
				return []
			return [{"text": "Geschlossen", "call": func() -> void: pass, "enabled": false, "note": "Morgens ist wieder jemand da."}]
	return []


func _add_prop(item: Dictionary) -> void:
	var place: Dictionary = _places[item["at"]]
	var node: Node3D = place["node"]
	var local := Vector3(item["side"], 0, place["model"]["half_z"] + item["out"])
	var at := node.to_global(local)
	local.y = floor_at(at) - node.global_position.y
	var turn := deg_to_rad(item.get("turn", 0.0))
	Props.spawn(item["model"], node, local, turn)
	if item.has("block"):
		var size: Array = item["block"]
		Props.block(node, local + Vector3.UP * size[1] / 2.0, Vector3(size[0], size[1], size[2]), Vector3(0, turn, 0))
	if item.has("light"):
		var hang := Vector3(0.5, 2.15, 0).rotated(Vector3.UP, turn)
		Props.spawn("lantern", node, local + hang)
		_lights.append(_lamp(node, local + hang + Vector3.DOWN * 0.1, 11.0))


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


func _add_smoke(node: Node3D, at: Vector3) -> void:
	var smoke := CPUParticles3D.new()
	var quad := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _smoke_texture
	quad.material = material
	smoke.mesh = quad
	smoke.amount = 14
	smoke.lifetime = 7.0
	smoke.preprocess = 7.0
	smoke.direction = Vector3.UP
	smoke.spread = 8.0
	smoke.initial_velocity_min = 0.5
	smoke.initial_velocity_max = 0.9
	smoke.gravity = Vector3(0.12, 0.05, 0.05)
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	smoke.scale_amount_curve = grow
	smoke.color_ramp = Gradient.new()
	smoke.color_ramp.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	smoke.color_ramp.colors = PackedColorArray([Color(0.75, 0.76, 0.8, 0.0), Color(0.75, 0.76, 0.8, 0.30), Color(0.85, 0.86, 0.9, 0.0)])
	smoke.position = at
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_range_end = 260.0
	node.add_child(smoke)
