class_name Fighter
extends Node3D
## Jemand in einem Gefecht: geht in Stellung, zielt, schießt, sucht neuen Platz, gibt auf oder bleibt verwundet sitzen.

signal fired(fighter: Fighter)

const WALK := 1.5
const RUN := 3.6
const GALLOP := 7.0
const RELOAD := Vector2(3.2, 6.5)
const HEALTH := 100.0
## Anteil der Getroffenen, die nicht mehr aufstehen.
const DEADLY := 0.5

var side := 0
var health := HEALTH
## "move", "fight", "down" (verwundet oder gefallen), "flee" oder "rest"
var mood := "move"
var is_bandaged := false
## Gefallen statt verwundet: liegt still und kann durchsucht werden.
var is_dead := false
var is_looted := false
var target: Node3D
var model: PlayerModel

var _rider: Rider
var _rifle: Node3D
var _goal := Vector3.ZERO
var _wait := 1.0
var _kick := 0.0
var _floor := Callable()
var _speed := 0.0
var _smoke: CPUParticles3D
var _flash: MeshInstance3D
var _loose := 0.0
var _fall := 0.0


func setup(new_side: int, kind: String, look: Dictionary, mounted: bool, floor_at: Callable) -> void:
	side = new_side
	_floor = floor_at
	if mounted:
		_rider = Rider.new()
		add_child(_rider)
		_rider.setup(kind, look, [Color(1.5, 1.35, 1.2), Color(0.8, 0.72, 0.68), Color(1.9, 1.6, 1.3)].pick_random())
		model = _rider.model
	else:
		model = PlayerModel.new()
		model.kind = kind
		model.look = look
		add_child(model)
	_rifle = Node3D.new()
	add_child(_rifle)
	Props.spawn("rifle", _rifle)
	_add_smoke()


func is_standing() -> bool:
	return mood != "down"


func is_mounted() -> bool:
	return _rider != null


func chest() -> Vector3:
	return model.bone_transform("Chest").origin


func muzzle() -> Vector3:
	return _rifle.global_transform * Vector3(0, 0, 0.75)


func go_to(place: Vector3) -> void:
	_goal = place
	mood = "move"


func flee(away: Vector3) -> void:
	if mood != "down":
		mood = "flee"
		_goal = global_position + away * 260.0


func rest() -> void:
	if mood != "down":
		mood = "rest"


## Getroffen. Liefert wahr, wenn die Person nicht weiterkämpfen kann.
func hit(damage: float) -> bool:
	if mood == "down":
		return false
	health -= damage
	_kick = 0.4
	if health > 0.0:
		return false
	mood = "down"
	is_dead = randf() < DEADLY
	_speed = 0.0
	if _rider:
		# Das Pferd läuft davon, der Reiter bleibt zurück.
		var place := model.global_transform
		_rider.remove_child(model)
		add_child(model)
		model.global_transform = Transform3D(place.basis, global_position)
		_loose = 12.0
	return true


func advance(delta: float) -> void:
	_kick = maxf(0.0, _kick - delta * 3.0)
	_wait -= delta
	var aim := false
	var pace := 0.0
	match mood:
		"move", "flee":
			pace = GALLOP if _rider and mood == "flee" else (RUN * 1.3 if _rider else RUN)
			if _flat(_goal) < 1.2:
				pace = 0.0
				mood = "fight" if mood == "move" else "rest"
				_wait = randf_range(0.4, 2.4)
		"fight":
			aim = is_instance_valid(target)
			if aim and _wait <= 0.0:
				_wait = randf_range(RELOAD.x, RELOAD.y)
				_shoot()
	_speed = move_toward(_speed, pace, delta * 6.0)
	_turn_and_walk(aim, delta)
	if is_dead:
		_lie_down(delta)
		if _rider:
			_run_off(delta)
	elif _rider and mood != "down":
		model.set_pose("ride_aim" if aim else "ride")
		_rider.advance(_speed, delta)
	else:
		model.set_pose("slide" if mood == "down" else ("aim" if aim else ("warm" if mood == "rest" and side == 1 else "stand")))
		model.advance(_speed, delta)
		if _rider:
			_run_off(delta)
	_place_rifle(aim)


func _turn_and_walk(aim: bool, delta: float) -> void:
	var way := (target.global_position if aim else _goal) - global_position
	if mood != "down" and mood != "rest" and Vector2(way.x, way.z).length() > 0.5:
		var turn := atan2(way.x, way.z)
		# Zu Fuß steht man seitlich, zu Pferd dreht sich das Tier mit.
		rotation.y = lerp_angle(rotation.y, turn - (Hunting.STANCE if aim and not _rider else 0.0), 1.0 - exp(-5.0 * delta))
	model.head_turn = lerpf(model.head_turn, Hunting.STANCE if aim and not _rider else 0.0, 1.0 - exp(-6.0 * delta))
	var step := global_basis.z * _speed * delta
	global_position = _floor.call(global_position.x + step.x, global_position.z + step.z)


func _shoot() -> void:
	_kick = 1.0
	_flash.global_position = muzzle()
	_smoke.global_position = muzzle()
	_smoke.restart()
	fired.emit(self)


## Sinkt auf den Rücken und bleibt so liegen.
func _lie_down(delta: float) -> void:
	if _fall >= 1.0:
		return
	_fall = minf(1.0, _fall + delta * 1.7)
	var share := _fall * _fall
	model.set_pose("stand")
	model.advance(0.0, delta)
	model.rotation.x = -PI / 2.0 * share
	model.position.y = 0.13 * share


func _run_off(delta: float) -> void:
	if _loose <= 0.0:
		return
	_loose -= delta
	_rider.visible = _loose > 0.0
	var place := _rider.global_position + _rider.global_basis.z * GALLOP * delta
	_rider.global_position = _floor.call(place.x, place.z)
	_rider.horse.advance(GALLOP, delta)


func _place_rifle(aim: bool) -> void:
	_flash.visible = _kick > 0.8 and mood != "down"
	if mood == "down":
		# Liegt neben der Hand im Schnee.
		_rifle.global_transform = Transform3D(global_basis * Basis(Vector3.BACK, PI / 2.0), global_position + global_basis * Vector3(0.62, 0.07, 0.1))
		return
	if aim:
		var shoulder := model.bone_transform("UpperArm_R").origin
		var way := (target.global_position + Vector3.UP * 1.2 - shoulder).normalized()
		var right := way.cross(Vector3.UP).normalized()
		_rifle.global_transform = Transform3D(Basis.looking_at(-way), shoulder - right * 0.10 + Vector3.UP * 0.07 + way * (0.52 - _kick * 0.07))
		model.grip("R", _rifle.global_transform * Vector3(0, -0.06, -0.24))
		model.grip("L", _rifle.global_transform * Vector3(0, -0.07, 0.08))
		return
	var facing := model.global_basis.orthonormalized()
	var tilt := facing * Basis(Vector3.BACK, -0.55) * Basis(Vector3.RIGHT, -PI / 2.0) * Basis(Vector3.BACK, PI / 2.0)
	_rifle.global_transform = Transform3D(tilt, chest() - facing.z * 0.20 + facing.y * 0.05)


func _add_smoke() -> void:
	var dot := GradientTexture2D.new()
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.gradient = Gradient.new()
	dot.gradient.set_color(0, Color.WHITE)
	dot.gradient.set_color(1, Color(1, 1, 1, 0))
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = dot
	var card := QuadMesh.new()
	card.material = look
	_smoke = CPUParticles3D.new()
	_smoke.mesh = card
	_smoke.top_level = true
	_smoke.emitting = false
	_smoke.one_shot = true
	_smoke.explosiveness = 0.9
	_smoke.amount = 7
	_smoke.lifetime = 2.2
	_smoke.direction = Vector3.UP
	_smoke.spread = 60.0
	_smoke.initial_velocity_min = 0.2
	_smoke.initial_velocity_max = 0.8
	_smoke.gravity = Vector3(0.5, 0.25, 0)
	_smoke.scale_amount_min = 0.35
	_smoke.scale_amount_max = 0.9
	_smoke.color = Color(0.72, 0.75, 0.80, 0.34)
	add_child(_smoke)
	var fire := look.duplicate() as StandardMaterial3D
	fire.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fire.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire.albedo_color = Color(1.0, 0.72, 0.32)
	var spark := QuadMesh.new()
	spark.size = Vector2(0.55, 0.55)
	spark.material = fire
	_flash = MeshInstance3D.new()
	_flash.mesh = spark
	_flash.top_level = true
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	add_child(_flash)


func _flat(place: Vector3) -> float:
	return Vector2(place.x - global_position.x, place.z - global_position.z).length()
