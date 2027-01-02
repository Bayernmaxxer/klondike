class_name Cave
extends Node3D
## Der alte Stollen am Ende der Westschlucht: Eingang in der Wand, innen Gänge, Quarzadern und ein verlassenes Lager.

signal message(text: String)
signal picked
signal dripped
signal gold_struck(grams: float)
signal progress_worth_saving

const FILE := "res://assets/cave/cave.json"
const MOUTH := Vector3(-278, 0, 262)
const MOUTH_TURN := 2.64
## Das Innere liegt tief unter der Landschaft.
const DEPTH := -260.0
const STRIKES := 3
const STRIKE_SECONDS := 0.9
const NUGGET := 14.0

var state: GameState
var region: CreekRegion
var quests: QuestLog
## Blendet ab, führt die Funktion aus und blendet wieder auf.
var fade := Callable()
var interactables: Array[Interactable] = []

var _inside := Node3D.new()
var _info := {}
var _veins: Array[Node3D] = []
var _entry: Interactable
var _exit: Interactable
var _work := 0.0
var _struck := Callable()
var _pick: Node3D
var _drip := 3.0
var _busy := false


func setup(new_region: CreekRegion, new_state: GameState, new_quests: QuestLog) -> void:
	region = new_region
	state = new_state
	quests = new_quests
	_info = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var ground := region.data.height_at(MOUTH.x, MOUTH.z)
	var mouth := add_mouth(self, Vector3(MOUTH.x, ground + 0.12, MOUTH.z), MOUTH_TURN, "KEIN ZUTRITT")
	_entry = Interactable.new(mouth.to_global(Vector3(0, 0, 1.0)), 2.3, func() -> Array[Dictionary]:
		var ready := state.backpack.has("lantern")
		return [{"text": "In den Stollen gehen", "call": _pass.bind(true), "enabled": ready,
			"note": "" if ready else "Stockfinster. Ohne Laterne hat das keinen Sinn."}])
	interactables.append(_entry)
	_build_inside()


## Eingang einer Mine mit Schild.
static func add_mouth(parent: Node3D, at: Vector3, turn: float, words: String) -> Node3D:
	var mouth := Props.spawn("adit", parent, at, turn)
	for side: float in [-1.2, 1.2]:
		Props.block(mouth, Vector3(side, 1.2, -1.0), Vector3(0.35, 2.8, 2.6))
	Props.block(mouth, Vector3(0, 1.2, -0.6), Vector3(2.4, 2.8, 0.2))
	var label := Label3D.new()
	label.text = words
	label.font_size = 48
	label.pixel_size = minf(0.0028, 0.055 / maxf(1.0, words.length()))
	label.modulate = Color(0.85, 0.78, 0.6)
	label.outline_size = 0
	label.shaded = true
	label.position = Vector3(0, 2.05, 0.335)
	label.visibility_range_end = 60.0
	mouth.add_child(label)
	return mouth


func is_busy() -> bool:
	return _work > 0.0 or _busy


func outside() -> Vector3:
	return _entry.position


func _build_inside() -> void:
	add_child(_inside)
	_inside.position = Vector3(MOUTH.x, DEPTH, MOUTH.z)
	_inside.visible = false
	var rock: Node3D = (load("res://assets/cave/cave.glb") as PackedScene).instantiate()
	_inside.add_child(rock)
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://world/cave/rock.gdshader")
	stone.set_shader_parameter("albedo", preload("res://assets/props/stone.jpg"))
	for part in Props.meshes(rock):
		part.material_override = stone
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var solid := part.mesh.create_trimesh_shape()
		solid.backface_collision = true
		shape.shape = solid
		body.add_child(shape)
		_inside.add_child(body)
	for at: Array in _info["beams"]:
		Props.spawn("mine_frame", _inside, Vector3(at[0], at[1], at[2]))
	# Tageslicht am Eingang
	var day := OmniLight3D.new()
	day.light_color = Color(0.75, 0.85, 1.0)
	day.omni_range = 7.0
	day.light_energy = 1.6
	day.position = Vector3(0, 1.6, 0.6)
	_inside.add_child(day)
	_exit = Interactable.new(_inside.position + Vector3(0, 0, 0.6), 2.0, func() -> Array[Dictionary]:
		return [{"text": "Ins Freie gehen", "call": _pass.bind(false)}])
	interactables.append(_exit)
	Props.block(_inside, Vector3(0, 1.2, 2.2), Vector3(4, 4, 0.4))
	for i in (_info["veins"] as Array).size():
		_add_vein(i)
	_add_camp()


func _add_vein(i: int) -> void:
	var at: Array = _info["veins"][i]["at"]
	var normal: Array = _info["veins"][i]["normal"]
	var node := Props.spawn("quartz", _inside, Vector3(at[0], at[1], at[2]))
	node.look_at(node.global_position - Vector3(normal[0], normal[1], normal[2]))
	_veins.append(node)
	node.visible = not state.flags.has("vein_%d" % i)
	interactables.append(Interactable.new(node.global_position + Vector3(normal[0], 0, normal[2]) * 0.8 + Vector3.DOWN * 0.8, 2.3, func() -> Array[Dictionary]:
		if state.flags.has("vein_%d" % i):
			return []
		var ready := state.backpack.has("pickaxe")
		return [{"text": "Quarzader aufschlagen", "call": _start_strike.bind(i), "enabled": ready,
			"note": "Im Quarz glitzert Gold." if ready else "Im Quarz glitzert Gold. Dafür brauchst du eine Spitzhacke."}]))


func _add_camp() -> void:
	var at: Array = _info["camp"]
	var spot := Vector3(at[0], at[1], at[2])
	Props.spawn("table", _inside, spot, 0.3)
	Props.spawn("stool", _inside, spot + Vector3(0.9, 0, 0.5), 1.0)
	Props.spawn("barrel", _inside, spot + Vector3(-1.5, 0, -0.6))
	var chest := Props.spawn("crate_a", _inside, spot + Vector3(1.6, 0, -0.9), 0.4)
	Props.block(_inside, spot + Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 0.8))
	interactables.append(Interactable.new(chest.global_position, 2.1, func() -> Array[Dictionary]:
		return [] if state.flags.has("cave_chest") else [{"text": "Kiste öffnen", "call": _open_chest}]))


func _open_chest() -> void:
	state.flags["cave_chest"] = "yes"
	state.add_gold(NUGGET)
	gold_struck.emit(NUGGET)
	message.emit("Unter altem Sacktuch: ein Goldklumpen und ein Zettel. „Für Jack, wenn er wiederkommt. E.“")
	if quests.step("mine") == 0:
		quests.advance("mine")
	progress_worth_saving.emit()


func _pass(entering: bool) -> void:
	if _busy or region.player.horse or region.player.sled:
		return
	_busy = true
	fade.call(func() -> void:
		if entering:
			enter()
		else:
			leave()
		_busy = false)


func enter() -> void:
	region.set_underground(true)
	_inside.visible = true
	region.player.global_position = _inside.position + Vector3(0, 0.15, -1.6)
	region.player.velocity = Vector3.ZERO
	region.player.reset_physics_interpolation()
	region.player.model.rotation.y = PI
	region.camera_rig.yaw = 0.0
	region.camera_rig.snap()


func leave() -> void:
	if not region.underground:
		return
	region.set_underground(false)
	_inside.visible = false
	var out := _entry.position + Vector3(sin(MOUTH_TURN), 0, cos(MOUTH_TURN)) * 1.2
	region.travel_to_point(out.x, out.z)
	region.player.model.rotation.y = MOUTH_TURN
	region.camera_rig.yaw = MOUTH_TURN + PI


func _start_strike(i: int) -> void:
	strike(_veins[i].global_position, break_vein.bind(i))


## Drei Schläge mit der Spitzhacke auf diese Stelle, dann geschieht `done`.
func strike(place: Vector3, done: Callable) -> void:
	_struck = done
	_work = STRIKES * STRIKE_SECONDS
	var way := place - region.player.global_position
	region.player.work_facing = atan2(way.x, way.z)
	region.player.model.set_pose("dig")
	_pick = Node3D.new()
	add_child(_pick)
	Props.spawn("pickaxe", _pick, Vector3(0, -0.2, 0))


func _process(delta: float) -> void:
	if state == null or not region.underground or (region.indoors and _work <= 0.0):
		return
	_drip -= delta
	if _drip <= 0.0:
		_drip = randf_range(2.0, 7.0)
		dripped.emit()
	if _work <= 0.0:
		return
	var before := _work
	_work -= delta
	var model := region.player.model
	var beat := fposmod(_work / STRIKE_SECONDS, 1.0)
	model.hand_sway = Vector2(0, sin(beat * TAU) * 0.8 + 0.5)
	_pick.global_position = model.hands()
	_pick.global_basis = model.global_basis.orthonormalized() * Basis(Vector3.RIGHT, 0.3 - sin(beat * TAU) * 0.8)
	if floori(before / STRIKE_SECONDS) != floori(_work / STRIKE_SECONDS):
		picked.emit()
	if _work > 0.0:
		return
	model.hand_sway = Vector2.ZERO
	model.set_pose("stand")
	region.player.work_facing = NAN
	_pick.queue_free()
	_struck.call()


## Je tiefer im Berg, desto reicher die Ader.
func break_vein(i: int) -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = state.gold_seed * 31 + i
	var grams := chance.randf_range(2.0, 4.5) * GoldField.ABUNDANCE * (1.0 + i * 0.12)
	state.flags["vein_%d" % i] = "done"
	_veins[i].visible = false
	state.add_gold(grams)
	gold_struck.emit(grams)
	message.emit("Der Quarz bricht auf: %s Gold!" % Market.weight(grams))
	progress_worth_saving.emit()

