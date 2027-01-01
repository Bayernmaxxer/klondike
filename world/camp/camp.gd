class_name Camp
extends Node3D
## Feuer, Zelt und Feuerholz in der Region.

signal message(text: String)
signal cook_requested
signal sleep_requested
signal progress_worth_saving
signal chopped

const FIRE_WOOD := 3
const HOURS_PER_WOOD := 1.1
const MAX_FUEL := 10.0
const FIRE_REACH := 5.0
const TENT_REACH := 2.6
const TREE_REACH := 2.4
const CHOP_SECONDS := 1.6

var state: GameState
var region: CreekRegion
var interactables: Array[Interactable] = []

var _nodes := {}
var _entries := {}
var _work_left := 0.0
var _axe: Node3D


func setup(new_region: CreekRegion, new_state: GameState) -> void:
	region = new_region
	state = new_state
	for item in state.camp:
		_show(item)


func is_busy() -> bool:
	return _work_left > 0.0


## 0 bis 1 je nach Nähe zum nächsten brennenden Feuer.
func fire_near(place: Vector3) -> float:
	var best := 0.0
	for item in state.camp:
		if item["kind"] == "fire" and item["fuel"] > 0.0:
			var distance := Vector2(item["x"] - place.x, item["z"] - place.z).length()
			best = maxf(best, 1.0 - smoothstep(FIRE_REACH * 0.5, FIRE_REACH, distance))
	for town: Town in region.towns():
		for fire: Campfire in town.fires:
			var away := Vector2(fire.global_position.x - place.x, fire.global_position.z - place.z).length()
			best = maxf(best, 1.0 - smoothstep(FIRE_REACH * 0.5, FIRE_REACH, away))
	return best


func shelter_near(place: Vector3) -> float:
	for item in state.camp:
		if item["kind"] == "tent" and Vector2(item["x"] - place.x, item["z"] - place.z).length() < TENT_REACH:
			return 1.0
	return 0.0


func wood_options() -> Array[Dictionary]:
	var tree := region.vegetation.nearest_tree(region.player.global_position, TREE_REACH)
	if not tree.is_finite():
		return []
	return [{"text": "Feuerholz hacken" if state.backpack.has("axe") else "Totholz sammeln", "call": _start_chopping.bind(tree)}]


func place(kind: String) -> void:
	var player := region.player
	var forward := player.model.global_basis.z.normalized()
	var spot := player.global_position + forward * (2.4 if kind == "tent" else 1.3)
	var data := region.data
	var low := INF
	var high := -INF
	var reach := 1.4 if kind == "tent" else 0.5
	for corner: Vector2 in [Vector2(-reach, -reach), Vector2(reach, -reach), Vector2(-reach, reach), Vector2(reach, reach)]:
		var height := data.height_at(spot.x + corner.x, spot.z + corner.y)
		low = minf(low, height)
		high = maxf(high, height)
		if data.water_depth_at(spot.x + corner.x, spot.z + corner.y) > 0.02:
			message.emit("Hier ist es zu nass.")
			return
	if high - low > (1.1 if kind == "tent" else 0.6):
		message.emit("Hier ist es zu steil.")
		return
	if kind == "fire":
		if not state.backpack.remove("firewood", FIRE_WOOD):
			message.emit("Ein Feuer braucht %d Stück Feuerholz. Such an den Bäumen." % FIRE_WOOD)
			return
	elif not state.backpack.remove("tent"):
		return
	var number := 1
	for other in state.camp:
		number = maxi(number, int(other["id"]) + 1)
	var item := {"id": number, "kind": kind, "x": spot.x, "z": spot.z, "turn": player.model.global_rotation.y + PI, "fuel": FIRE_WOOD * HOURS_PER_WOOD if kind == "fire" else 0.0}
	state.camp.append(item)
	_show(item)
	message.emit("Das Feuer brennt." if kind == "fire" else "Das Zelt steht.")
	progress_worth_saving.emit()


## Lässt Feuer über Spielstunden abbrennen.
func burn(hours: float) -> void:
	for item: Dictionary in state.camp.duplicate():
		if item["kind"] != "fire" or item["fuel"] <= -1.5:
			continue
		var was: float = item["fuel"]
		item["fuel"] = was - hours
		(_nodes[int(item["id"])] as Campfire).set_strength(smoothstep(0.0, 1.5, item["fuel"]) if item["fuel"] > 0.0 else 0.0)
		if was > 0.0 and item["fuel"] <= 0.0 and region.player.global_position.distance_to((_nodes[int(item["id"])] as Node3D).global_position) < 30.0:
			message.emit("Das Feuer ist ausgegangen.")
		# Kalte Feuerstellen verschwinden nach einem Tag.
		if item["fuel"] < -1.4:
			_remove(item)


func _process(delta: float) -> void:
	if _work_left <= 0.0:
		return
	var before := _work_left
	_work_left -= delta
	var model := region.player.model
	var beat := fposmod(_work_left / CHOP_SECONDS * 2.0, 1.0)
	model.hand_sway = Vector2(0, sin(beat * TAU) * 0.7)
	if _axe:
		_axe.global_position = model.hands()
		_axe.global_basis = model.global_basis.orthonormalized() * Basis(Vector3.RIGHT, 0.4 + sin(beat * TAU) * 0.9)
	if floori(before / CHOP_SECONDS * 2.0) != floori(_work_left / CHOP_SECONDS * 2.0) and state.backpack.has("axe"):
		chopped.emit()
	if _work_left > 0.0:
		return
	model.hand_sway = Vector2.ZERO
	model.set_pose("stand")
	region.player.work_facing = NAN
	if _axe:
		_axe.queue_free()
		_axe = null
	var amount := 3 if state.backpack.has("axe") else 1
	while amount > 0 and not state.backpack.can_add("firewood", amount):
		amount -= 1
	if amount == 0:
		message.emit("Dein Rucksack ist voll.")
	else:
		state.backpack.add("firewood", amount)
		message.emit("+%d Feuerholz (jetzt %d)" % [amount, state.backpack.count("firewood")])
	if Input.is_action_pressed("use") and amount > 0:
		var tree := region.vegetation.nearest_tree(region.player.global_position, TREE_REACH)
		if tree.is_finite():
			_start_chopping(tree)


func _start_chopping(tree: Vector3) -> void:
	_work_left = CHOP_SECONDS
	var here := region.player.global_position
	region.player.work_facing = atan2(tree.x - here.x, tree.z - here.z)
	region.player.model.set_pose("dig")
	if state.backpack.has("axe") and _axe == null:
		_axe = Node3D.new()
		add_child(_axe)
		Props.spawn("axe", _axe, Vector3(0, -0.1, 0))


func _show(item: Dictionary) -> void:
	var node: Node3D = Campfire.new() if item["kind"] == "fire" else Node3D.new()
	add_child(node)
	var ground := region.data.height_at(item["x"], item["z"])
	var snow := region.data.snow_depth_at(item["x"], item["z"]) if Settings.winter else 0.0
	node.global_position = Vector3(item["x"], ground + snow * (0.26 if item["kind"] == "fire" else 0.55), item["z"])
	if item["kind"] == "fire" and region.snow.tracks:
		# Platz fürs Feuer freitreten.
		region.snow.tracks.press(Vector2(item["x"], item["z"]), Vector2.RIGHT, Vector2(0.75, 0.75), 1.0)
	node.rotation.y = item["turn"]
	if item["kind"] == "tent":
		Props.spawn("tent", node)
		Props.block(node, Vector3(0, 0.8, -0.2), Vector3(1.7, 1.6, 2.2))
	else:
		(node as Campfire).set_strength(smoothstep(0.0, 1.5, item["fuel"]) if item["fuel"] > 0.0 else 0.0)
	_nodes[int(item["id"])] = node
	var entry := Interactable.new(node.global_position, 2.9 if item["kind"] == "tent" else 2.2, _options.bind(item))
	_entries[int(item["id"])] = entry
	interactables.append(entry)


func _options(item: Dictionary) -> Array[Dictionary]:
	if item["kind"] == "tent":
		return [
			{"text": "Schlafen", "call": sleep_requested.emit},
			{"text": "Zelt abbauen", "call": _pack_tent.bind(item)}]
	var burning: bool = item["fuel"] > 0.0
	var wood := state.backpack.count("firewood")
	var note := ("Brennt noch etwa %d Stunden." % ceili(item["fuel"])) if burning else "Das Feuer ist aus."
	var result: Array[Dictionary] = []
	if burning:
		result.append({"text": "Kochen und essen", "call": cook_requested.emit, "note": note})
	result.append({"text": "Holz nachlegen (du hast %d)" % wood, "call": _feed.bind(item), "enabled": wood > 0 and item["fuel"] < MAX_FUEL, "note": note})
	return result


func _feed(item: Dictionary) -> void:
	if state.backpack.remove("firewood"):
		item["fuel"] = minf(MAX_FUEL, maxf(item["fuel"], 0.0) + HOURS_PER_WOOD)
		(_nodes[int(item["id"])] as Campfire).set_strength(smoothstep(0.0, 1.5, item["fuel"]))


func _pack_tent(item: Dictionary) -> void:
	if not state.backpack.add("tent"):
		message.emit("Das Zelt ist zu schwer für deinen vollen Rucksack.")
		return
	_remove(item)
	progress_worth_saving.emit()


func _remove(item: Dictionary) -> void:
	interactables.erase(_entries[int(item["id"])])
	_entries.erase(int(item["id"]))
	(_nodes[int(item["id"])] as Node3D).queue_free()
	_nodes.erase(int(item["id"]))
	for i in state.camp.size():
		if state.camp[i]["id"] == item["id"]:
			state.camp.remove_at(i)
			break
