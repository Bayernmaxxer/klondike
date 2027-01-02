class_name Horse
extends Node3D
## Das Pferd: wartet, kommt auf Pfiff und trägt die Figur. Beim Reiten bewegt Player sich selbst und das Pferd folgt.

signal message(text: String)

const PRICE := 4000
const TROT := 3.8
const GALLOP := 8.6
const COME_SPEED := 6.5
## Weiter weg kommt es nicht zu Fuß, sondern taucht in Hörweite auf.
const CALL_RANGE := 80.0
const SADDLE := Vector3(0, 1.60, 0.0)
const MAX_WADING := 1.7

var state: GameState
var region: CreekRegion
var interactable: Interactable
var is_ridden := false
var is_coming := false
## Schneller mit dem Vollblut aus dem Salon Fontaine.
var swiftness: float:
	get:
		return Luxury.COMET_SPEED if state and Luxury.has(state, "comet") else 1.0
var model := AnimalModel.new()

var _body := StaticBody3D.new()
var _mood := 0.0
var _walk_speed := 0.0
var _detour := 0.0


func setup(new_region: CreekRegion, new_state: GameState) -> void:
	region = new_region
	state = new_state
	model.kind = "horse"
	add_child(model)
	model.stepped.connect(_print_hoof)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 1.5, 1.9)
	shape.shape = box
	shape.position.y = 0.95
	_body.add_child(shape)
	add_child(_body)
	interactable = Interactable.new(Vector3.INF, 2.4, _options)
	_restore()


func is_owned() -> bool:
	return not state.horse.is_empty()


## Nach dem Kauf steht das Pferd noch beim Verkäufer.
func buy() -> void:
	state.horse = {"x": global_position.x, "z": global_position.z, "turn": rotation.y}
	model.show_saddle(true)
	state.changed.emit()


func mount() -> void:
	var player := region.player
	is_ridden = true
	state.flags["mount"] = "horse"
	is_coming = false
	_body.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(global_position.x, player.global_position.y, global_position.z)
	player.mount(self)


func dismount() -> void:
	if not is_ridden:
		return
	var player := region.player
	is_ridden = false
	player.dismount()
	var side := global_basis.x
	for option: Vector3 in [side * 1.1, -side * 1.1, -global_basis.z * 1.9]:
		if not player.test_move(player.global_transform.translated(Vector3.UP * 0.2), option):
			player.global_position += option
			break
	player.reset_physics_interpolation()
	_body.process_mode = Node.PROCESS_MODE_INHERIT
	_remember()


## Pfiff: Das Pferd kommt angelaufen.
func whistle() -> void:
	if not is_owned() or is_ridden:
		return
	var here := region.player.global_position
	if _flat_distance(here) > CALL_RANGE:
		var behind := region.camera_rig.global_basis.z
		var start := atan2(behind.x, behind.z)
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
			var spot := here + Vector3(sin(start + turn), 0, cos(start + turn)) * 45.0
			if region.data.water_depth_at(spot.x, spot.z) < 0.1 and maxf(absf(spot.x), absf(spot.z)) < RegionData.PLAY_RADIUS:
				global_position = Vector3(spot.x, 0, spot.z)
				break
	is_coming = true


func _restore() -> void:
	if is_owned():
		global_position = Vector3(state.horse["x"], 0, state.horse["z"])
		rotation.y = state.horse["turn"]
	else:
		# Steht bei Samuel zum Verkauf.
		var cabin := region.town.building("cabin_c")
		global_position = cabin.to_global(Vector3(-4.6, 0, 3.4))
		rotation.y = cabin.rotation.y + 0.5
		model.show_saddle(false)
	global_position.y = _ground(global_position)


func _remember() -> void:
	state.horse = {"x": snappedf(global_position.x, 0.01), "z": snappedf(global_position.z, 0.01), "turn": snappedf(rotation.y, 0.01)}


func _options() -> Array[Dictionary]:
	if is_ridden:
		return [{"text": "Absteigen", "call": dismount}]
	if not is_owned():
		return [{"text": "Das Pferd ansehen", "call": func() -> void: message.emit("Ein ruhiger Brauner. Er gehört Samuel Turner, frag ihn.")}]
	return [{"text": "Aufsitzen", "call": mount}]


func _physics_process(delta: float) -> void:
	if region == null:
		return
	if is_ridden:
		var player := region.player
		global_position = player.global_position
		global_position.y += player.sink()
		rotation.y = player.heading
		model.head_down = 0.0
		model.advance(player.ground_speed(), delta)
	else:
		_live(delta)
	interactable.position = region.player.global_position if is_ridden else global_position
	visible = is_ridden or _flat_distance(region.player.global_position) < 260.0


func _live(delta: float) -> void:
	var player := region.player
	var goal := 0.0
	if is_coming:
		var way := player.global_position - global_position
		way.y = 0.0
		if way.length() < 3.0:
			is_coming = false
			_remember()
		else:
			goal = minf(COME_SPEED, way.length() * 0.8 + 1.0)
			var wanted := atan2(way.x, way.z) + _steer(way.length())
			rotation.y = rotate_toward(rotation.y, wanted, 3.2 * delta)
	_walk_speed = move_toward(_walk_speed, goal, 5.0 * delta)
	if _walk_speed > 0.0:
		global_position += global_basis.z * _walk_speed * delta
	global_position.y = lerpf(global_position.y, _ground(global_position), 1.0 - exp(-9.0 * delta)) if is_coming or _walk_speed > 0.0 else _ground(global_position)
	_mood -= delta
	if _mood <= 0.0:
		_mood = randf_range(4.0, 11.0)
		model.head_down = 1.0 if randf() < 0.45 and not is_coming else 0.0
	if is_coming:
		model.head_down = 0.0
	var to := player.global_position - global_position
	var angle := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	var turn := clampf(angle, -0.9, 0.9) if to.length() < 7.0 and absf(angle) < 2.2 and model.head_down < 0.5 else 0.0
	model.head_turn = lerpf(model.head_turn, turn, 1.0 - exp(-3.0 * delta))
	model.advance(_walk_speed, delta)


## Weicht Bäumen und Häusern aus: Drehung zur Seite, solange vorn etwas im Weg ist.
func _steer(distance: float) -> float:
	var from := global_position + Vector3.UP * 1.0
	var space := get_world_3d().direct_space_state
	var blocked := func(angle: float) -> bool:
		var way := global_basis.z.rotated(Vector3.UP, angle)
		var ray := PhysicsRayQueryParameters3D.create(from, from + way * minf(4.5, distance))
		ray.exclude = [region.player.get_rid(), _body.get_rid()]
		return not space.intersect_ray(ray).is_empty()
	if blocked.call(0.0):
		_detour = 0.9 if not blocked.call(0.7) else -0.9
	else:
		_detour = move_toward(_detour, 0.0, 0.02)
	return _detour


func _ground(at: Vector3) -> float:
	return maxf(region.data.height_at(at.x, at.z) + region.terrain.snow_depth_at(at.x, at.z) * 0.3, region.town.floor_at(at) if _flat_distance(region.town.building("hotel").global_position) < 90.0 else -INF)


func _flat_distance(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()


func _print_hoof(side: String, foot: Vector3) -> void:
	if _flat_distance(region.player.global_position) < 25.0:
		region.snow.step(side, foot, global_basis.z, 2.0)
		if is_ridden:
			region.player.stepped_on_hoof.emit(foot, region.player.ground_speed())
