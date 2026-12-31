class_name Player
extends CharacterBody3D
## Spielfigur: Bewegung relativ zur Kamera. Die Darstellung übernimmt PlayerModel.

signal stepped(side: String, foot: Vector3, direction: Vector3, speed: float)

const ACCELERATION := 9.0
const TURN_SPEED := 9.0
const GRAVITY := 18.0
## Tiefer geht die Figur nicht ins Wasser.
const MAX_WADING := 1.1

var controls: ControlInput
var camera_rig: CameraRig
var region: CreekRegion
## Nur für Tests: feste Laufrichtung in Weltkoordinaten.
var scripted_move := Vector3.ZERO

## Faktor auf das Lauftempo, sinkt bei Kälte und Hunger.
var strength := 1.0
## Während einer Arbeit bleibt die Figur stehen und blickt in diese Richtung (NAN = frei).
var work_facing := NAN

@onready var model: PlayerModel = $Model


func _ready() -> void:
	model.stepped.connect(func(side: String, foot: Vector3) -> void:
		stepped.emit(side, foot, model.global_basis.z.normalized(), ground_speed()))


func _physics_process(delta: float) -> void:
	var direction := scripted_move
	var run := false
	if controls:
		var input := controls.move_vector()
		var yaw := camera_rig.yaw if camera_rig else 0.0
		direction = Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
		run = controls.wants_run()
	if not is_nan(work_facing):
		direction = Vector3.ZERO
		model.rotation.y = lerp_angle(model.rotation.y, work_facing, 1.0 - exp(-6.0 * delta))
	var speed := (Gait.RUN_SPEED if run else Gait.WALK_SPEED) * minf(direction.length(), 1.0)
	speed *= lerpf(1.0, 0.45, clampf(water_depth() / 0.7, 0.0, 1.0))
	speed *= _snow_factor() * strength
	var target := direction.normalized() * speed
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(target, ACCELERATION * delta)
	flat = _keep_out_of_deep_water(flat)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	if direction.length_squared() > 0.01:
		model.rotation.y = lerp_angle(
			model.rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-TURN_SPEED * delta))
	move_and_slide()
	_keep_in_bounds()
	# Der Schnee trägt etwas: Die Figur sinkt nicht bis auf den Boden ein.
	model.position.y = lerpf(model.position.y, _snow_depth() * 0.22, 1.0 - exp(-8.0 * delta))
	model.advance(ground_speed(), delta)


func ground_speed() -> float:
	var real := get_real_velocity()
	return Vector2(real.x, real.z).length()


func water_depth() -> float:
	return _water_at(global_position)


## Ort und Blickrichtung des Mundes, für die Atemwolke.
func mouth() -> Transform3D:
	return model.global_transform.translated_local(Vector3(0, 1.62, 0.14))


func _water_at(point: Vector3) -> float:
	if region == null:
		return 0.0
	var bottom := region.data.height_at(point.x, point.z)
	return maxf(0.0, region.data.water_depth_at(point.x, point.z) - maxf(0.0, point.y - bottom))


func _keep_out_of_deep_water(flat: Vector3) -> Vector3:
	var now := region.data.water_depth_at(global_position.x, global_position.z) if region else 0.0
	for option: Vector3 in [flat, Vector3(flat.x, 0, 0), Vector3(0, 0, flat.z)]:
		var ahead := global_position + option.normalized() * 0.7
		if region == null or region.data.water_depth_at(ahead.x, ahead.z) <= maxf(MAX_WADING, now):
			return option
	return Vector3.ZERO


func _snow_depth() -> float:
	return region.terrain.snow_depth_at(global_position.x, global_position.z) if region else 0.0


func _snow_factor() -> float:
	var depth := _snow_depth()
	if depth <= 0.0:
		return 1.0
	return SnowTracks.speed_factor(depth, region.snow.tracks.compression_at(Vector2(global_position.x, global_position.z)))


func _keep_in_bounds() -> void:
	var limit := RegionData.PLAY_RADIUS
	global_position.x = clampf(global_position.x, -limit, limit)
	global_position.z = clampf(global_position.z, -limit, limit)
