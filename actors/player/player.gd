class_name Player
extends CharacterBody3D
## Spielfigur: Bewegung relativ zur Kamera. Die Darstellung übernimmt PlayerModel.

signal stepped(side: String, foot: Vector3, direction: Vector3, speed: float)

const ACCELERATION := 9.0
const TURN_SPEED := 9.0
const GRAVITY := 18.0

var controls: ControlInput
var camera_rig: CameraRig
var shape: CreekShape
var region: CreekRegion
## Nur für Tests: feste Laufrichtung in Weltkoordinaten.
var scripted_move := Vector3.ZERO

@onready var _model: PlayerModel = $Model


func _ready() -> void:
	_model.stepped.connect(func(side: String, foot: Vector3) -> void:
		stepped.emit(side, foot, _model.global_basis.z.normalized(), ground_speed()))


func _physics_process(delta: float) -> void:
	var direction := scripted_move
	var run := false
	if controls:
		var input := controls.move_vector()
		var yaw := camera_rig.yaw if camera_rig else 0.0
		direction = Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
		run = controls.wants_run()
	var speed := (Gait.RUN_SPEED if run else Gait.WALK_SPEED) * minf(direction.length(), 1.0)
	speed *= lerpf(1.0, 0.45, clampf(water_depth() / 0.7, 0.0, 1.0))
	speed *= _snow_factor()
	var target := direction.normalized() * speed
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(target, ACCELERATION * delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	if direction.length_squared() > 0.01:
		_model.rotation.y = lerp_angle(
			_model.rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-TURN_SPEED * delta))
	move_and_slide()
	_keep_in_bounds()
	# Der Schnee trägt etwas: Die Figur sinkt nicht bis auf den Boden ein.
	_model.position.y = lerpf(_model.position.y, _snow_depth() * 0.22, 1.0 - exp(-8.0 * delta))
	_model.advance(ground_speed(), delta)


func ground_speed() -> float:
	var real := get_real_velocity()
	return Vector2(real.x, real.z).length()


func water_depth() -> float:
	if shape == null:
		return 0.0
	return maxf(0.0, shape.water_height(global_position.z) - global_position.y)


## Ort und Blickrichtung des Mundes, für die Atemwolke.
func mouth() -> Transform3D:
	return _model.global_transform.translated_local(Vector3(0, 1.62, 0.14))


func _snow_depth() -> float:
	return region.terrain.snow_depth_at(global_position.x, global_position.z) if region else 0.0


func _snow_factor() -> float:
	var depth := _snow_depth()
	if depth <= 0.0:
		return 1.0
	return SnowTracks.speed_factor(depth, region.snow.tracks.compression_at(Vector2(global_position.x, global_position.z)))


func _keep_in_bounds() -> void:
	var limit := CreekShape.PLAY_RADIUS
	global_position.x = clampf(global_position.x, -limit, limit)
	global_position.z = clampf(global_position.z, -limit, limit)
