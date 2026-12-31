class_name CameraRig
extends Node3D
## Schulterkamera: folgt der Figur weich und weicht Hindernissen aus.

const DISTANCE := 3.1
const SHOULDER := Vector3(0.42, 0.0, 0.0)
const PIVOT_HEIGHT := 1.55
const CLEARANCE := 0.45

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
		yaw = wrapf(yaw - look.x, -PI, PI)
		pitch = clampf(pitch - look.y, -1.15, 0.75)
	rotation = Vector3(pitch, yaw, 0)
	global_position = global_position.lerp(_pivot(), 1.0 - exp(-14.0 * delta))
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
	var fast := clampf((target.ground_speed() - 2.5) / 2.5, 0.0, 1.0)
	camera.fov = lerpf(camera.fov, 62.0 + 6.0 * fast, 1.0 - exp(-4.0 * delta))


## Länge des Arms, bei der die Kamera noch über dem Schnee schwebt.
func _free_length() -> float:
	if not ground_height.is_valid():
		return DISTANCE
	var start := _arm.global_position
	var back := global_basis.z
	for i in range(1, 13):
		var length := DISTANCE * i / 12.0
		var point := start + back * length
		if point.y < ground_height.call(point.x, point.z) + CLEARANCE:
			return maxf(0.7, length - DISTANCE / 12.0)
	return DISTANCE


func _pivot() -> Vector3:
	return target.get_global_transform_interpolated().origin + Vector3.UP * PIVOT_HEIGHT
