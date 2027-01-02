class_name Animal
extends Node3D
## Ein wildes Tier: grast, erschrickt, flieht oder jagt. Entscheidet selbst, Wildlife setzt es in die Welt.

signal bitten(power: float)
signal harvested(animal: Animal)

const KINDS := {
	"caribou": {"name": "Karibu", "walk": 1.0, "run": 8.5, "notice": 34.0, "health": 100.0, "radius": 0.40, "length": 0.75, "gives": {"meat": 4, "hide": 1}},
	"hare": {"name": "Hase", "walk": 1.0, "run": 7.0, "notice": 13.0, "health": 10.0, "radius": 0.15, "length": 0.12, "gives": {"meat": 1, "hare_fur": 1}},
	"wolf": {"name": "Wolf", "walk": 2.6, "run": 7.2, "notice": 90.0, "health": 60.0, "radius": 0.27, "length": 0.45, "gives": {"wolf_pelt": 1}},
	"fox": {"name": "Polarfuchs", "walk": 1.3, "run": 7.6, "notice": 26.0, "health": 20.0, "radius": 0.18, "length": 0.22, "gives": {"fox_fur": 1}, "model": "wolf", "size": 0.5, "tint": [1.75, 1.8, 1.9]},
}
const CIRCLE := 8.5
const BITE_REACH := 1.5
const FIRE_FEAR := 15.0

var kind := "caribou"
var info := {}
var health := 100.0
## calm, flee, stalk (umkreisen), lunge (angreifen), dead
var mood := "calm"
var model := AnimalModel.new()
var interactable: Interactable
var slot := 0.0

var _region: CreekRegion
var _camp: Camp
var _goal_speed := 0.0
var _speed := 0.0
var _heading := 0.0
var _wanted := 0.0
var _wait := 0.0
var _think := randf() * 0.2
var _patience := 0.0
var _flee_time := 0.0


func setup(region: CreekRegion, camp: Camp, new_kind: String, place: Vector3) -> void:
	_region = region
	_camp = camp
	kind = new_kind
	info = KINDS[kind]
	health = info["health"]
	model.kind = info.get("model", kind)
	model.size = info.get("size", 1.0)
	model.scale = Vector3.ONE * model.size
	if info.has("tint"):
		model.even = 0.92
		model.tint = Color(info["tint"][0], info["tint"][1], info["tint"][2])
	if kind == "hare" and not Settings.winter:
		model.tint = Color(0.42, 0.32, 0.24)
	add_child(model)
	global_position = Vector3(place.x, _ground(place), place.z)
	_heading = randf() * TAU
	_wanted = _heading
	rotation.y = _heading
	_patience = randf_range(4.0, 8.0)
	if kind == "wolf":
		mood = "stalk"
	model.stepped.connect(func(side: String, foot: Vector3) -> void:
		if _distance() < 22.0 and kind != "hare":
			region.snow.step("%d%s" % [get_instance_id(), side], foot, global_basis.z, 1.0))
	interactable = Interactable.new(Vector3.INF, 2.2, func() -> Array[Dictionary]:
		return [{"text": "%s ausnehmen" % info["name"], "call": harvested.emit.bind(self)}])


## Mitte des Körpers und Richtung von hinten nach vorn, für Treffer.
func body_line() -> PackedVector3Array:
	var middle := global_position + Vector3.UP * model.leg_length() * 1.03
	var along := global_basis.z * float(info["length"])
	return PackedVector3Array([middle - along, middle + along])


## Wahr, wenn das Tier stirbt.
func hit(damage: float) -> bool:
	if mood == "dead":
		return false
	health -= damage
	if health > 0.0:
		scare(_region.player.global_position)
		return false
	mood = "dead"
	model.is_dead = true
	_goal_speed = 0.0
	return true


func scare(from: Vector3) -> void:
	if mood == "dead":
		return
	mood = "flee"
	_flee_time = randf_range(9.0, 14.0)
	var away := global_position - from
	_wanted = atan2(away.x, away.z) + randf_range(-0.5, 0.5)
	_think = 0.0


func _physics_process(delta: float) -> void:
	if _region == null:
		return
	_think -= delta
	if _think <= 0.0 and mood != "dead":
		_think = 0.15
		_decide()
	var turn := 5.0 if kind != "caribou" else 2.8
	_heading = rotate_toward(_heading, _wanted, turn * delta)
	_speed = move_toward(_speed, _goal_speed, (14.0 if mood == "dead" or kind != "caribou" else 6.0) * delta)
	rotation.y = _heading
	if _speed > 0.01:
		var step := Vector3(sin(_heading), 0, cos(_heading)) * _speed * delta
		var limit := RegionData.PLAY_RADIUS - 5.0
		global_position.x = clampf(global_position.x + step.x, -limit, limit)
		global_position.z = clampf(global_position.z + step.z, -limit, limit)
	global_position.y = lerpf(global_position.y, _ground(global_position), 1.0 - exp(-12.0 * delta))
	model.advance(_speed, delta)
	interactable.position = global_position if mood == "dead" and _speed < 0.1 else Vector3.INF


func _decide() -> void:
	var player := _region.player
	var distance := _distance()
	var to := player.global_position - global_position
	_wait -= 0.15
	match mood:
		"calm":
			if distance < _notice_range():
				scare(player.global_position)
				return
			if _wait <= 0.0:
				_wait = randf_range(3.0, 9.0)
				var grazing := randf() < 0.65
				_goal_speed = 0.0 if grazing else float(info["walk"])
				model.head_down = 1.0 if grazing and randf() < 0.8 else 0.0
				_wanted = _heading + randf_range(-1.1, 1.1)
			model.head_turn = 0.0
		"flee":
			_flee_time -= 0.15
			model.head_down = 0.0
			_goal_speed = info["run"]
			if _flee_time <= 0.0 and distance > _notice_range() * 1.5:
				mood = "calm"
				_wait = 0.0
			elif distance < 25.0 and kind != "wolf":
				_wanted = lerp_angle(_wanted, atan2(-to.x, -to.z), 0.2)
		"stalk":
			_stalk(to, distance)
		"lunge":
			_wanted = atan2(to.x, to.z)
			_goal_speed = info["run"]
			model.head_down = 0.0
			if _camp.fire_near(player.global_position) > 0.0:
				_give_up_lunge()
			elif distance < BITE_REACH:
				bitten.emit(1.0)
				_give_up_lunge()
	_avoid()


func _stalk(to: Vector3, distance: float) -> void:
	var ring := CIRCLE + slot * 1.5
	var safe := _camp.fire_near(_region.player.global_position) > 0.0
	if safe:
		ring = FIRE_FEAR + slot * 3.0
	_patience -= 0.15 if distance < ring + 6.0 else 0.0
	model.head_down = 0.25
	if distance > ring + 5.0:
		_wanted = atan2(to.x, to.z)
		_goal_speed = info["run"] if distance > 30.0 else 4.2
	else:
		var side := 1.0 if slot < 1.5 else -1.0
		_wanted = atan2(to.x, to.z) + side * (PI * 0.5 + clampf((ring - distance) * 0.25, -0.8, 1.2))
		_goal_speed = info["walk"]
		if _patience <= 0.0:
			_patience = randf_range(5.0, 9.0)
			if not safe:
				mood = "lunge"


func _give_up_lunge() -> void:
	mood = "stalk"
	_patience = randf_range(5.0, 9.0)


## Laute Schritte und Reiter fallen früher auf.
func _notice_range() -> float:
	var player := _region.player
	var factor := 1.0
	if player.horse or player.sled:
		factor = 1.5
	elif player.ground_speed() > 3.0:
		factor = 1.5
	elif player.ground_speed() < 1.0 or not is_nan(player.aim_yaw):
		factor = 0.65
	return float(info["notice"]) * factor


func _avoid() -> void:
	if _goal_speed <= 0.0:
		return
	var reach := 2.0 + _speed * 0.5
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var angle := _wanted + turn
		var spot := global_position + Vector3(sin(angle), 0, cos(angle)) * reach
		if _region.data.water_depth_at(spot.x, spot.z) < 0.5 and not _region.vegetation.nearest_tree(Vector3(spot.x, _ground(spot), spot.z), 1.3).is_finite():
			_wanted = angle
			return


func _distance() -> float:
	var to := _region.player.global_position - global_position
	return Vector2(to.x, to.z).length()


func _ground(at: Vector3) -> float:
	return _region.data.height_at(at.x, at.z) + _region.terrain.snow_depth_at(at.x, at.z) * (0.75 if kind == "hare" else 0.4)
