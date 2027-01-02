class_name CameraRig
extends Node3D
## Schulterkamera: folgt der Figur weich und weicht Hindernissen aus.

const DISTANCE := 3.1
const SHOULDER := Vector3(0.42, 0.0, 0.0)
const PIVOT_HEIGHT := 1.55
const CLEARANCE := 0.45
## Beim Reiten weiter weg und höher.
const RIDE_DISTANCE := 5.2
const RIDE_HEIGHT := 2.15

var target: Player
var controls: ControlInput
## Höhe von Boden samt Schnee an einer Stelle, damit die Kamera nie eintaucht.
var ground_height := Callable()
var yaw := 0.0
var pitch := -0.12
var camera := Camera3D.new()
## Liefert während einer Arbeit die feste Kameraposition (Transform3D), sonst leer.
var close_up := Callable()
var _close := 0.0
var _riding := 0.0
## Zielen: nah über die Schulter, mit leichtem Wandern des Laufs.
var is_aiming := false
var sway := Vector2.ZERO
var _aiming := 0.0

var _arm := SpringArm3D.new()
var _close_transform := Transform3D.IDENTITY
var _was_close := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sphere := SphereShape3D.new()
	sphere.radius = 0.2
	_arm.shape = sphere
	_arm.spring_length = DISTANCE
	_arm.position = SHOULDER
	add_child(_arm)
	camera.fov = 62.0
	camera.near = 0.15
	camera.far = 7000.0
	_arm.add_child(camera)


func attach(player: Player) -> void:
	target = player
	_arm.add_excluded_object(player.get_rid())
	global_position = _pivot()


## Nach einem Ortswechsel ohne Schwenk direkt zur Figur.
func snap() -> void:
	global_position = target.global_position + Vector3.UP * PIVOT_HEIGHT


func _process(delta: float) -> void:
	if target == null:
		return
	if controls and not close_up.is_valid():
		var look := controls.take_look()
		look *= lerpf(1.0, 0.5, _aiming)
		yaw = wrapf(yaw - look.x, -PI, PI)
		pitch = clampf(pitch - look.y, -1.15, 0.75)
	rotation = Vector3(pitch + sway.y, yaw + sway.x, 0)
	_aiming = move_toward(_aiming, 1.0 if is_aiming else 0.0, delta * 5.0)
	_arm.position = SHOULDER.lerp(Vector3(0.52, 0.06, 0.0), _aiming)
	_riding = move_toward(_riding, 1.0 if target.horse or target.canoe or target.sled else 0.0, delta * 1.5)
	global_position = global_position.lerp(_pivot(), 1.0 - exp(-14.0 * delta))
	_arm.position = _free_shoulder(_arm.position)
	_arm.spring_length = _free_length()
	_close = move_toward(_close, 1.0 if close_up.is_valid() else 0.0, delta * 1.6)
	if close_up.is_valid():
		_close_transform = close_up.call()
	if _close > 0.0:
		var free := _arm.global_transform.translated_local(Vector3(0, 0, _arm.get_hit_length()))
		camera.global_transform = free.interpolate_with(_close_transform, smoothstep(0.0, 1.0, _close))
		_was_close = true
	elif _was_close:
		_was_close = false
		camera.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, _arm.get_hit_length()))
	var fast := clampf((target.ground_speed() - (2.5 if target.horse == null and target.canoe == null and target.sled == null else 4.5)) / 2.5, 0.0, 1.0)
	camera.fov = lerpf(camera.fov, lerpf(62.0 + 6.0 * fast, 38.0, _aiming), 1.0 - exp((-4.0 - 8.0 * _aiming) * delta))


## Steht die Figur dicht an einer Wand, rückt die Kamera über ihren Kopf statt in die Wand.
func _free_shoulder(wanted: Vector3) -> Vector3:
	var reach := wanted.length() + 0.3
	var way := global_basis * wanted.normalized()
	var ray := PhysicsRayQueryParameters3D.create(global_position, global_position + way * reach)
	ray.exclude = [target.get_rid()]
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if wall.is_empty():
		return wanted
	return wanted * clampf((global_position.distance_to(wall["position"]) - 0.3) / wanted.length(), 0.0, 1.0)


## Länge des Arms, bei der die Kamera noch über dem Schnee schwebt.
func _free_length() -> float:
	var full := lerpf(DISTANCE, RIDE_DISTANCE, smoothstep(0.0, 1.0, _riding))
	full = lerpf(full, 1.35, _aiming)
	if not ground_height.is_valid():
		return full
	var start := _arm.global_position
	var back := global_basis.z
	for i in range(1, 13):
		var length := full * i / 12.0
		var point := start + back * length
		if point.y < ground_height.call(point.x, point.z) + CLEARANCE:
			return maxf(0.7, length - full / 12.0)
	return full


func _pivot() -> Vector3:
	return target.get_global_transform_interpolated().origin + Vector3.UP * lerpf(PIVOT_HEIGHT, RIDE_HEIGHT, smoothstep(0.0, 1.0, _riding))
