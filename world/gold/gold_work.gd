class_name GoldWork
extends Node3D
## Schürfen in der Region: Pfanne schwenken und Waschrinnen betreiben.

signal message(text: String)
signal pan_started(run: PanRun)
signal pan_ended
signal progress_worth_saving
signal gold_found(grams: float)
signal shoveled

## So nah muss Wasser zum Waschen sein.
const WATER_REACH := 2.0
const SHOVEL_SECONDS := 1.1
const SHOVEL_BONUS := 1.5

var state: GameState
var region: CreekRegion
var field: GoldField
var run: PanRun
var interactables: Array[Interactable] = []

var _random := RandomNumberGenerator.new()
var _view: PanView
var _cursor := Vector2.ZERO
var _finished_for := -1.0
var _grams := 0.0
var _sluice_nodes := {}
var _shovel_left := 0.0
var _shovel_target: SluiceRun
var _shovel_node: Node3D


func setup(new_region: CreekRegion, new_state: GameState) -> void:
	region = new_region
	state = new_state
	_random.randomize()
	field = GoldField.new(region.data.waters, state.gold_seed)
	field.load_taken(state.gold_taken)
	if region.is_home():
		for sluice in state.sluices:
			_show_sluice(sluice)


func is_busy() -> bool:
	return run != null or _shovel_left > 0.0


## Handlungen am Boden, wenn nichts anderes in der Nähe ist.
func ground_options() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var here := region.player.global_position
	if not region.is_home() or not can_wash_at(here):
		return result
	if state.backpack.has("gold_pan"):
		result.append({"text": "Gold waschen", "call": start_panning, "note": GoldField.describe(field.grade_at(here.x, here.z))})
	if state.backpack.has("sluice"):
		result.append({"text": "Waschrinne aufstellen", "call": place_sluice})
	return result


func can_wash_at(here: Vector3) -> bool:
	return region.player.water_depth() < 0.6 and not is_nan(_water_direction(here))


func start_panning() -> void:
	var player := region.player
	var here := player.global_position
	var dug := field.dig(here.x, here.z, SHOVEL_BONUS if state.backpack.has("shovel") else 1.0, _random)
	state.gold_taken = field.save_state()["taken"]
	run = PanRun.new(dug)
	run.shaking = state.vitals.shaking()
	_finished_for = -1.0
	_cursor = Vector2.ZERO
	player.work_facing = _water_direction(here)
	player.model.set_pose("pan")
	if _view == null:
		_view = PanView.new()
		add_child(_view)
	_view.fill(run)
	region.camera_rig.close_up = _pan_camera
	pan_started.emit(run)


func stop_panning() -> void:
	if run == null:
		return
	run = null
	region.player.work_facing = NAN
	region.player.model.set_pose("stand")
	region.player.model.hand_sway = Vector2.ZERO
	region.camera_rig.close_up = Callable()
	if _view:
		_view.queue_free()
		_view = null
	pan_ended.emit()


## Wartet das Ergebnis auf die nächste Pfanne?
func is_pan_finished() -> bool:
	return run != null and _finished_for >= 0.0


func result_text() -> String:
	return "%s Gold%s" % [Market.weight(_grams), " – ein Nugget!" if run and run.nugget > 0.0 and run.kept > 0.15 else ""]


func place_sluice() -> void:
	if not state.backpack.has("shovel"):
		message.emit("Dafür brauchst du auch eine Schaufel.")
		return
	var here := region.player.global_position
	var facing := _water_direction(here)
	var spot := here + Vector3(sin(facing), 0, cos(facing)) * 1.6
	var depth := region.data.water_depth_at(spot.x, spot.z)
	if depth < 0.08 or depth > 0.9:
		message.emit("Stell dich näher an fließendes, flaches Wasser.")
		return
	for other in state.sluices:
		if Vector2(other.x - spot.x, other.z - spot.z).length() < 5.0:
			message.emit("Hier steht schon eine Waschrinne.")
			return
	state.backpack.remove("sluice")
	var sluice := SluiceRun.new()
	sluice.x = spot.x
	sluice.z = spot.z
	sluice.y = region.data.height_at(spot.x, spot.z) + depth
	sluice.turn = _flow_angle(spot)
	state.sluices.append(sluice)
	_show_sluice(sluice)
	message.emit("Waschrinne aufgestellt. Schaufle Kies hinein, das Wasser macht den Rest.")
	progress_worth_saving.emit()


func _process(delta: float) -> void:
	if state == null or not region.is_built:
		return
	for sluice in state.sluices:
		sluice.update(delta)
	if _shovel_left > 0.0:
		_shovel(delta)
	if run:
		_pan(delta)


func _pan(delta: float) -> void:
	var controls := region.controls
	var before := _cursor
	if controls:
		if _finished_for > 0.6 and controls.move_vector().length() > 0.5:
			stop_panning()
			return
		var look := controls.take_look()
		_cursor = (_cursor + look * 5.5).limit_length(1.0)
		if Input.is_action_pressed("steady"):
			# Gleichmäßiges, vorsichtiges Schwenken ohne Maus.
			_cursor = Vector2.from_angle(before.angle() + TAU * 0.8 * delta) * 0.85
	var turned := 0.0
	if before.length() > 0.15 and _cursor.length() > 0.15:
		turned = absf(before.angle_to(_cursor)) / TAU
	run.update(minf(turned / maxf(delta, 0.001), 4.0) * smoothstep(0.1, 0.6, _cursor.length()), delta)
	var model := region.player.model
	model.hand_sway = model.hand_sway.lerp(Vector2(_cursor.x * 0.10, -_cursor.y * 0.07), 1.0 - exp(-12.0 * delta))
	_view.global_position = model.hands() + Vector3(0, -0.05, 0) + model.global_basis.z * 0.06
	_view.rotation.y = model.global_rotation.y + PI
	_view.show_run(run, _cursor, delta)
	if run.is_done():
		if _finished_for < 0.0:
			_finished_for = 0.0
			_grams = run.result() * (Luxury.PAN_BONUS if Luxury.has(state, "gold_pan_fine") else 1.0)
			state.stats["pans"] += 1
			state.add_gold(_grams)
			gold_found.emit(_grams)
		_finished_for += delta


func _pan_camera() -> Transform3D:
	var model := region.player.model
	var forward := model.global_basis.z.normalized()
	var target := model.hands()
	# Leicht vor dem Gesicht, damit der Hut nicht im Bild ist.
	var eye := target + Vector3.UP * 0.50 + forward * 0.12
	return Transform3D(Basis.IDENTITY, eye).looking_at(target + forward * 0.10, forward)


func _show_sluice(sluice: SluiceRun) -> void:
	var node := Node3D.new()
	add_child(node)
	node.global_position = Vector3(sluice.x, sluice.y - 0.25, sluice.z)
	node.rotation.y = sluice.turn
	Props.spawn("sluice", node)
	Props.block(node, Vector3(0, 0.4, 0), Vector3(0.6, 1.0, 3.6))
	_sluice_nodes[sluice] = node
	interactables.append(Interactable.new(node.global_position, 3.4, _sluice_options.bind(sluice)))


func _sluice_options(sluice: SluiceRun) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	result.append({
		"text": "Kies schaufeln (%d/%d)" % [sluice.loads.size(), SluiceRun.CAPACITY], "call": _start_shovel.bind(sluice),
		"enabled": sluice.can_load() and state.backpack.has("shovel"), "hold": true,
		"note": "" if state.backpack.has("shovel") else "Du brauchst eine Schaufel.",
	})
	if sluice.caught > 0.0:
		result.append({"text": "Gold entnehmen (%s)" % Market.weight(sluice.caught), "call": _collect.bind(sluice)})
	elif sluice.loads.is_empty():
		result.append({"text": "Waschrinne abbauen", "call": _take_sluice.bind(sluice)})
	return result


func _start_shovel(sluice: SluiceRun) -> void:
	if _shovel_left > 0.0 or not sluice.can_load():
		return
	_shovel_target = sluice
	shoveled.emit()
	_shovel_left = SHOVEL_SECONDS
	var player := region.player
	player.work_facing = atan2(sluice.x - player.global_position.x, sluice.z - player.global_position.z)
	player.model.set_pose("dig")
	if _shovel_node == null:
		_shovel_node = Node3D.new()
		add_child(_shovel_node)
		Props.spawn("shovel", _shovel_node, Vector3(0, -0.75, 0))


func _shovel(delta: float) -> void:
	_shovel_left -= delta
	var model := region.player.model
	var swing := sin(clampf(1.0 - _shovel_left / SHOVEL_SECONDS, 0.0, 1.0) * TAU)
	model.hand_sway = Vector2(0, -swing * 0.45)
	_shovel_node.global_position = model.hands()
	_shovel_node.global_basis = model.global_basis.orthonormalized() * Basis(Vector3.RIGHT, -0.95 - swing * 0.7)
	if _shovel_left > 0.0:
		return
	var here := region.player.global_position
	_shovel_target.add_load(field.dig(here.x, here.z, SluiceRun.SHOVEL * SHOVEL_BONUS, _random))
	state.gold_taken = field.save_state()["taken"]
	if Input.is_action_pressed("use") and _shovel_target.can_load():
		_shovel_left = SHOVEL_SECONDS
		shoveled.emit()
		return
	model.hand_sway = Vector2.ZERO
	model.set_pose("stand")
	region.player.work_facing = NAN
	_shovel_node.queue_free()
	_shovel_node = null


func _collect(sluice: SluiceRun) -> void:
	var grams := sluice.collect()
	state.add_gold(grams)
	gold_found.emit(grams)
	message.emit("%s Gold aus der Rinne geholt." % Market.weight(grams))
	progress_worth_saving.emit()


func _take_sluice(sluice: SluiceRun) -> void:
	if not state.backpack.add("sluice"):
		message.emit("Die Rinne ist zu schwer für deinen vollen Rucksack.")
		return
	state.sluices.erase(sluice)
	var node: Node3D = _sluice_nodes[sluice]
	_sluice_nodes.erase(sluice)
	for entry in interactables:
		if entry.position == node.global_position:
			interactables.erase(entry)
			break
	node.queue_free()
	message.emit("Waschrinne eingepackt.")
	progress_worth_saving.emit()


## Richtung zum tiefsten Wasser in Reichweite, NAN ohne Wasser.
func _water_direction(here: Vector3) -> float:
	var best := NAN
	var deepest := 0.06
	for i in 12:
		var angle := TAU * i / 12.0
		var depth := region.data.water_depth_at(here.x + sin(angle) * WATER_REACH, here.z + cos(angle) * WATER_REACH)
		if depth > deepest:
			deepest = depth
			best = angle
	return best


## Drehung, bei der das untere Ende der Rinne flussabwärts zeigt.
func _flow_angle(spot: Vector3) -> float:
	var nearest := INF
	var angle := 0.0
	for water: Dictionary in region.data.waters:
		var points: Array = water["points"]
		for i in points.size() - 1:
			var distance := Vector2(points[i][0] - spot.x, points[i][1] - spot.z).length_squared()
			if distance < nearest:
				nearest = distance
				angle = atan2(points[i][0] - points[i + 1][0], points[i][1] - points[i + 1][1])
	return angle
