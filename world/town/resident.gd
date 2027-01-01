class_name Resident
extends Node3D
## Eine Bewohnerin oder ein Bewohner: folgt dem Tagesablauf, läuft über die Straße, schaut die Spielfigur an.

const SPEED := 1.3
const VIEW := 75.0
## Weiter weg oder nach Zeitsprüngen wird nicht gelaufen, sondern gleich umgesetzt.
const SKIP_DISTANCE := 95.0
const NOTICE := 4.5

var id := ""
var info := {}
var interactable: Interactable
var spot_name := ""
var is_inside := false
## Während eines Gesprächs bleibt die Person stehen und blickt hierhin.
var partner: Node3D

var _town: Town
var _model := PlayerModel.new()
var _path: Array[Vector3] = []
var _spot := {}
var _lane := 0.0
var _seen_hours := -1.0
var _body := StaticBody3D.new()
var _time := randf() * 10.0
var _facing := 0.0


func setup(town: Town, new_id: String, new_info: Dictionary) -> void:
	_town = town
	id = new_id
	info = new_info
	name = id.capitalize()
	_lane = fposmod(hash(id) * 0.37, 7.0) - 3.5
	_model.kind = info["kind"]
	_model.look = info["look"]
	add_child(_model)
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		part.visibility_range_end = VIEW
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	_body.add_child(shape)
	add_child(_body)
	interactable = Interactable.new(Vector3.INF, 2.3, func() -> Array[Dictionary]:
		return [{"text": "Mit %s sprechen" % info["name"], "call": func() -> void: _town.talk_requested.emit(self)}])


func face() -> Transform3D:
	return _model.bone_transform("Head")


func can_talk() -> bool:
	return not is_inside and _path.is_empty()


func is_walking() -> bool:
	return not _path.is_empty()


## Setzt die Person passend zur Uhrzeit ohne Weg an ihren Ort.
func snap(hours: float) -> void:
	_seen_hours = hours
	spot_name = Routine.spot_at(info["schedule"], fposmod(hours, 24.0))
	_spot = _town.resolve(info["spots"][spot_name])
	_path.clear()
	global_position = _spot["position"]
	_arrive()


func _process(delta: float) -> void:
	if _spot.is_empty():
		return
	var hours := _town.hours()
	var camera := get_viewport().get_camera_3d()
	var distance := camera.global_position.distance_to(global_position) if camera else 0.0
	var wanted := Routine.spot_at(info["schedule"], fposmod(hours, 24.0))
	if absf(hours - _seen_hours) > 0.4 or (wanted != spot_name and distance > SKIP_DISTANCE):
		snap(hours)
	elif wanted != spot_name and partner == null:
		spot_name = wanted
		var from: Dictionary = _spot
		_spot = _town.resolve(info["spots"][wanted])
		_path = _town.route(global_position, from, _spot, _lane)
		is_inside = false
	_seen_hours = hours
	var speed := _walk(delta) if partner == null else 0.0
	visible = not is_inside and distance < VIEW + 10.0
	_body.process_mode = Node.PROCESS_MODE_DISABLED if is_inside or is_walking() else Node.PROCESS_MODE_INHERIT
	interactable.position = global_position if can_talk() else Vector3.INF
	_model.ground = _floor_below if distance < 30.0 else Callable()
	if visible:
		_behave(delta, distance)
		_model.advance(speed, delta)


func _floor_below(x: float, z: float) -> float:
	return _town.floor_at(Vector3(x, global_position.y, z))


func _walk(delta: float) -> float:
	if _path.is_empty():
		return 0.0
	var left := SPEED * delta
	while left > 0.0 and not _path.is_empty():
		var way := _path[0] - global_position
		way.y = 0.0
		if way.length() <= left:
			left -= way.length()
			global_position = Vector3(_path[0].x, global_position.y, _path[0].z)
			_path.pop_front()
		else:
			global_position += way.normalized() * left
			_facing = atan2(way.x, way.z)
			left = 0.0
	global_position.y = lerpf(global_position.y, _town.floor_at(global_position), 1.0 - exp(-9.0 * delta))
	if _path.is_empty():
		_arrive()
	return SPEED


func _arrive() -> void:
	is_inside = _spot["pose"] == "in"
	_facing = _spot["facing"]
	global_position = _spot["position"]
	_model.rotation.y = _facing if not is_inside else _model.rotation.y


func _behave(delta: float, distance: float) -> void:
	_time += delta
	var pose: String = _spot["pose"]
	var target := _facing
	var turn := 0.0
	var player := _town.player()
	if player and not is_walking():
		var to := player.global_position - global_position
		var angle := wrapf(atan2(to.x, to.z) - _model.rotation.y, -PI, PI)
		if partner and pose != "sit":
			target = atan2(to.x, to.z)
		if partner or (distance < 12.0 and to.length() < NOTICE and absf(angle) < 1.7):
			turn = clampf(angle, -1.0, 1.0)
	_model.head_turn = lerpf(_model.head_turn, turn, 1.0 - exp(-5.0 * delta))
	_model.rotation.y = lerp_angle(_model.rotation.y, target, 1.0 - exp(-6.0 * delta))
	_model.hand_sway = Vector2.ZERO
	if is_walking():
		_model.set_pose("stand")
	elif partner:
		_model.set_pose("sit" if pose == "sit" else "talk")
		_model.hand_sway = Vector2(sin(_time * 1.3) * 0.05, sin(_time * 1.9) * 0.10)
	elif pose == "hammer":
		_model.set_pose("counter")
		var beat := fposmod(_time * 0.9, 1.0)
		_model.hand_sway = Vector2(0, 0.75 * smoothstep(0.0, 0.7, beat) * (1.0 - smoothstep(0.75, 0.85, beat)))
		if beat < delta * 0.9 and distance < 30.0:
			_town.hammered.emit(global_position)
	else:
		_model.set_pose(pose)
		if pose == "talk":
			_model.hand_sway = Vector2(sin(_time * 1.1) * 0.05, maxf(0.0, sin(_time * 0.7)) * 0.16)
