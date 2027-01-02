class_name Player
extends CharacterBody3D
## Spielfigur: Bewegung relativ zur Kamera. Die Darstellung übernimmt PlayerModel.

signal stepped(side: String, foot: Vector3, direction: Vector3, speed: float)
signal slide_ended
signal stepped_on_hoof(foot: Vector3, speed: float)

const ACCELERATION := 9.0
const TURN_SPEED := 9.0
const GRAVITY := 18.0
## Tiefer geht die Figur nicht ins Wasser.
const MAX_WADING := 1.1
## So schnell kann ein Pferd wenden (Bogenmaß je Sekunde), im Galopp langsamer.
const RIDE_TURN := 2.4

var controls: ControlInput
var camera_rig: CameraRig
var region: CreekRegion
## Nur für Tests: feste Laufrichtung in Weltkoordinaten.
var scripted_move := Vector3.ZERO

## Faktor auf das Lauftempo, sinkt bei Kälte und Hunger.
var strength := 1.0
## Mit einer Last auf dem Rücken geht es langsamer und nur im Schritt.
var load_factor := 1.0
## Rutscht gerade auf dem Hosenboden einen Hang hinunter.
var is_sliding := false
## Der Rodelschlitten unter der Figur oder null (dann rutscht sie auf dem Hosenboden).
var toboggan: Node3D
## Mit Schneeschuhen sinkt man kaum ein.
var has_snowshoes := false
## Während einer Arbeit bleibt die Figur stehen und blickt in diese Richtung (NAN = frei).
var work_facing := NAN
## Blickrichtung beim Zielen (NAN = nicht).
var aim_yaw := NAN
## Das Pferd unter der Figur oder null.
var horse: Horse
## Das Kanu unter der Figur oder null.
var canoe: Canoe
## Das Hundegespann vor der Figur oder null.
var sled: DogSled
## Will gerade vorwärts, für den Paddelschlag.
var wants_to_paddle := false
## Blickrichtung des Pferdes oder Kanus.
var heading := 0.0

var _slide_time := 0.0
var _slide_step := 0.0

@onready var model: PlayerModel = $Model


func _ready() -> void:
	model.ground = _ground_below
	model.stepped.connect(func(side: String, foot: Vector3) -> void:
		stepped.emit(side, foot, model.global_basis.z.normalized(), ground_speed()))


## Für die Füße: Geländehöhe, auf Brücken, Decks und im Stollen dagegen eben.
func _ground_below(x: float, z: float) -> float:
	if region.underground or horse or canoe or sled:
		return 0.0
	if absf(region.data.height_at(global_position.x, global_position.z) - global_position.y) > 0.5:
		return 0.0
	return region.data.height_at(x, z)


func mount(new_horse: Horse) -> void:
	horse = new_horse
	heading = horse.rotation.y
	model.set_pose("ride")
	(($Shape as CollisionShape3D).shape as CapsuleShape3D).radius = 0.55
	velocity = Vector3.ZERO


func dismount() -> void:
	horse = null
	model.set_pose("stand")
	(($Shape as CollisionShape3D).shape as CapsuleShape3D).radius = 0.28
	model.position = Vector3.ZERO
	model.rotation.y = heading
	velocity = Vector3.ZERO


func board(new_canoe: Canoe) -> void:
	canoe = new_canoe
	heading = canoe.rotation.y
	model.set_pose("paddle")
	(($Shape as CollisionShape3D).shape as CapsuleShape3D).radius = 0.5
	velocity = Vector3.ZERO


func board_sled(new_sled: DogSled) -> void:
	sled = new_sled
	heading = sled.rotation.y
	model.set_pose("mush")
	(($Shape as CollisionShape3D).shape as CapsuleShape3D).radius = 0.4
	velocity = Vector3.ZERO


func leave_sled() -> void:
	sled = null
	dismount()


func disembark() -> void:
	canoe = null
	wants_to_paddle = false
	model.set_pose("stand")
	model.hand_sway = Vector2.ZERO
	(($Shape as CollisionShape3D).shape as CapsuleShape3D).radius = 0.28
	model.position = Vector3.ZERO
	model.rotation.y = heading
	velocity = Vector3.ZERO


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
	if is_sliding:
		_slide(direction.limit_length(1.0), delta)
		return
	if canoe:
		_paddle(direction.limit_length(1.0), run, delta)
		return
	if sled:
		_mush(direction.limit_length(1.0), run, delta)
		return
	if horse:
		_ride(direction.limit_length(1.0), run, delta)
		return
	var speed := (Gait.RUN_SPEED if run and load_factor >= 1.0 else Gait.WALK_SPEED) * minf(direction.length(), 1.0)
	speed *= lerpf(1.0, 0.45, clampf(water_depth() / 0.7, 0.0, 1.0))
	speed *= _snow_factor() * strength * load_factor
	if not is_nan(aim_yaw):
		speed = minf(speed, 1.1)
	var target := direction.normalized() * speed
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(target, ACCELERATION * delta)
	flat = _keep_out_of_deep_water(flat)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	if not is_nan(aim_yaw):
		model.rotation.y = lerp_angle(model.rotation.y, aim_yaw, 1.0 - exp(-14.0 * delta))
	elif direction.length_squared() > 0.01:
		model.rotation.y = lerp_angle(
			model.rotation.y, atan2(direction.x, direction.z), 1.0 - exp(-TURN_SPEED * delta))
	move_and_slide()
	_keep_in_bounds()
	# Der Schnee trägt etwas: Die Figur sinkt nicht bis auf den Boden ein.
	model.position.y = lerpf(model.position.y, sink(), 1.0 - exp(-8.0 * delta))
	model.advance(ground_speed(), delta)


func start_toboggan() -> void:
	toboggan = Node3D.new()
	model.add_child(toboggan)
	Furniture.add(toboggan, ["toboggan", 0, 0, 0], true)
	# Die Figur sitzt auf dem Schlitten, nicht im Schnee.
	toboggan.position = Vector3(0, -0.06, -0.38)
	start_slide()


func start_slide() -> void:
	is_sliding = true
	_slide_time = 0.0
	model.set_pose("slide")
	var down := -_gradient().normalized()
	velocity = Vector3(down.x, 0, down.y) * 2.5


func stop_slide() -> void:
	if not is_sliding:
		return
	is_sliding = false
	if toboggan:
		toboggan.queue_free()
		toboggan = null
	model.set_pose("stand")
	model.rotation.x = 0.0
	velocity = Vector3.ZERO
	slide_ended.emit()


## Ist der Hang hier steil genug zum Rodeln?
func on_slope() -> bool:
	return _gradient().length() > 0.16 and water_depth() <= 0.0


## Steigung des Geländes in x und z.
func _gradient() -> Vector2:
	var here := global_position
	return Vector2(
		region.data.height_at(here.x + 1.0, here.z) - region.data.height_at(here.x - 1.0, here.z),
		region.data.height_at(here.x, here.z + 1.0) - region.data.height_at(here.x, here.z - 1.0)) * 0.5


## Rutschen: Der Hang zieht, Schnee und Luft bremsen, mit links und rechts lenkt man ein wenig.
func _slide(direction: Vector3, delta: float) -> void:
	_slide_time += delta
	var slope := _gradient()
	var flat := Vector3(velocity.x, 0, velocity.z)
	flat += Vector3(-slope.x, 0, -slope.y) * 9.8 / (1.0 + slope.length_squared()) * delta
	if flat.length() > 0.5:
		var side := flat.normalized().cross(Vector3.UP)
		flat += side * side.dot(direction) * (8.0 if toboggan else 4.5) * delta
		if toboggan:
			# Ein Stamm voraus: Die Figur lehnt sich von selbst ein wenig zur freien Seite.
			var tree := region.vegetation.nearest_tree(global_position + flat.normalized() * 3.5, 2.6)
			if tree.is_finite():
				var beside := side.dot(tree - global_position)
				flat -= side * (1.0 if beside >= 0.0 else -1.0) * 16.0 * delta
	var speed := flat.length()
	flat = flat.normalized() * maxf(0.0, speed - ((0.55 if toboggan else 1.3) + (0.014 if toboggan else 0.019) * speed * speed) * delta)
	velocity = Vector3(flat.x, slope.dot(Vector2(flat.x, flat.z)) - 1.0, flat.z)
	move_and_slide()
	_keep_in_bounds()
	if flat.length() > 0.5:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(flat.x, flat.z), 1.0 - exp(-7.0 * delta))
		var fall := -slope.dot(Vector2(flat.x, flat.z).normalized())
		model.rotation.x = lerp_angle(model.rotation.x, atan(fall), 1.0 - exp(-7.0 * delta))
	model.position.y = lerpf(model.position.y, _snow_depth() * 0.85 + 0.08 if toboggan else 0.05, 1.0 - exp(-8.0 * delta))
	model.advance(0.0, delta)
	_slide_step -= delta
	if _slide_step <= 0.0:
		_slide_step = 0.11
		stepped.emit("L", global_position, flat.normalized(), speed * 0.5)
	if _slide_time > 1.0 and (ground_speed() < 1.0 or not is_nan(work_facing)) or _slide_time > 60.0 or water_depth() > 0.25:
		stop_slide()


## So weit trägt der Schnee über dem Boden.
func sink() -> float:
	return _snow_depth() * (0.55 if has_snowshoes else 0.22)


## Reiten: Das Pferd läuft immer nach vorn und dreht sich in die gewünschte Richtung.
func _ride(direction: Vector3, run: bool, delta: float) -> void:
	var speed := 0.0
	var now := ground_speed()
	if direction.length_squared() > 0.01:
		var angle := wrapf(atan2(direction.x, direction.z) - heading, -PI, PI)
		heading = wrapf(rotate_toward(heading, heading + angle, RIDE_TURN * lerpf(1.0, 0.55, clampf(now / Horse.GALLOP, 0.0, 1.0)) * delta), -PI, PI)
		speed = (Horse.GALLOP if run else Horse.TROT) * horse.swiftness * direction.length() * lerpf(1.0, 0.25, smoothstep(0.7, 2.4, absf(angle)))
	speed *= lerpf(1.0, 0.4, clampf(water_depth() / 0.9, 0.0, 1.0)) * lerpf(1.0, _snow_factor(), 0.45)
	var ahead := Vector3(sin(heading), 0, cos(heading))
	if _is_blocked(ahead):
		speed = 0.0
		now = minf(now, 0.6)
	now = move_toward(now, speed, (4.5 if speed > now else 7.5) * delta)
	var flat := _keep_out_of_deep_water(ahead * now)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()
	_keep_in_bounds()
	model.rotation.y = heading
	model.advance(0.0, delta)
	# Die Hüfte sitzt im Sattel, auch wenn der Rücken schwingt.
	var back := horse.model.bone_transform("Body")
	var seat := back.origin + Vector3.UP * (Horse.SADDLE.y - horse.model.leg_length() - 0.02) - ahead * 0.05
	model.global_position += seat - model.bone_transform("Hips").origin


## Hundeschlitten: Die Hunde ziehen, er gleitet lange aus und lenkt nur in Fahrt. Gegen die Fahrtrichtung bremst.
func _mush(direction: Vector3, run: bool, delta: float) -> void:
	var now := ground_speed()
	var goal := 0.0
	var change := 1.5
	if direction.length_squared() > 0.01:
		var angle := wrapf(atan2(direction.x, direction.z) - heading, -PI, PI)
		if absf(angle) > 2.35 and now > 0.6:
			change = 6.5
		else:
			var grip := smoothstep(0.0, 2.5, maxf(now, 0.9)) * lerpf(1.25, 0.62, clampf(now / DogTeam.GALLOP, 0.0, 1.0))
			heading = wrapf(rotate_toward(heading, heading + angle, grip * delta), -PI, PI)
			goal = sled.pace(run, Vector3(sin(heading), 0, cos(heading))) * lerpf(1.0, 0.45, smoothstep(0.6, 2.2, absf(angle)))
			change = 3.0 if goal > now else 1.5
	var ahead := Vector3(sin(heading), 0, cos(heading))
	if _is_blocked(ahead, 4.2, 0.75):
		goal = 0.0
		change = 12.0
		# Vor einem Hindernis lässt sich das Gespann auf der Stelle herumführen.
		if direction.length_squared() > 0.01:
			heading = wrapf(rotate_toward(heading, atan2(direction.x, direction.z), 1.1 * delta), -PI, PI)
			ahead = Vector3(sin(heading), 0, cos(heading))
	now = move_toward(now, goal, change * delta)
	var flat := ahead * now
	var front := global_position + ahead * 4.0
	if region.data.water_depth_at(front.x, front.z) > 0.12:
		flat = Vector3.ZERO
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()
	_keep_in_bounds()
	model.rotation.y = heading
	model.advance(0.0, delta)
	model.position.y = sink() + 0.11
	model.grip("L", sled.handle(1.0))
	model.grip("R", sled.handle(-1.0))


## Paddeln: träge in der Kurve, gleitet aus, und der Fluss schiebt ein wenig mit.
func _paddle(direction: Vector3, run: bool, delta: float) -> void:
	wants_to_paddle = direction.length_squared() > 0.01
	var resting := not is_nan(work_facing)
	var ahead := Vector3(sin(heading), 0, cos(heading))
	var flat := Vector3(velocity.x, 0, velocity.z)
	var stream := Vector3(Canoe.CURRENT, 0, 0) if region.data.water_depth_at(global_position.x, global_position.z) > 1.3 and not resting else Vector3.ZERO
	var now := maxf(0.0, (flat - stream).dot(ahead))
	var speed := 0.0
	if wants_to_paddle:
		var angle := wrapf(atan2(direction.x, direction.z) - heading, -PI, PI)
		heading = wrapf(rotate_toward(heading, heading + angle, lerpf(0.75, 1.05, clampf(now / Canoe.CRUISE, 0.0, 1.0)) * delta), -PI, PI)
		speed = (Canoe.HARD if run else Canoe.CRUISE) * strength * direction.length() * lerpf(1.0, 0.25, smoothstep(0.5, 2.2, absf(angle)))
		ahead = Vector3(sin(heading), 0, cos(heading))
	now = move_toward(now, speed, (1.5 if speed > now else (2.5 if resting else 0.7)) * delta)
	flat = _keep_afloat(ahead * now + stream)
	velocity = flat
	move_and_slide()
	_keep_in_bounds()
	velocity.y = 0.0
	global_position.y = lerpf(global_position.y, canoe.surface(global_position), 1.0 - exp(-5.0 * delta))
	model.rotation.y = heading
	model.advance(0.0, delta)
	model.global_position += global_position + Vector3.UP * 0.20 - ahead * 0.55 - model.bone_transform("Hips").origin


func _keep_afloat(flat: Vector3) -> Vector3:
	var now := region.data.water_depth_at(global_position.x, global_position.z)
	for option: Vector3 in [flat, Vector3(flat.x, 0, 0), Vector3(0, 0, flat.z)]:
		if option.length_squared() < 0.0001:
			continue
		var at := global_position + option.normalized() * 1.3
		var depth := region.data.water_depth_at(at.x, at.z)
		if depth >= Canoe.MIN_DEPTH or depth > now:
			return option
	return Vector3.ZERO


## Der Pferdekopf ragt weit vor die Figur.
func _is_blocked(ahead: Vector3, reach := 1.5, height := 1.1) -> bool:
	var from := global_position + Vector3.UP * height
	var ray := PhysicsRayQueryParameters3D.create(from, from + ahead * reach)
	ray.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func ground_speed() -> float:
	var real := get_real_velocity()
	return Vector2(real.x, real.z).length()


func water_depth() -> float:
	return _water_at(global_position)


## Ort und Blickrichtung des Mundes, für die Atemwolke.
func mouth() -> Transform3D:
	return model.global_transform.translated_local(Vector3(0, 1.62, 0.14))


func _water_at(point: Vector3) -> float:
	if region == null or region.underground:
		return 0.0
	var bottom := region.data.height_at(point.x, point.z)
	return maxf(0.0, region.data.water_depth_at(point.x, point.z) - maxf(0.0, point.y - bottom))


func _keep_out_of_deep_water(flat: Vector3) -> Vector3:
	var now := water_depth()
	if region and region.underground:
		return flat
	for option: Vector3 in [flat, Vector3(flat.x, 0, 0), Vector3(0, 0, flat.z)]:
		var ahead := global_position + option.normalized() * 0.7
		if region == null or region.data.water_depth_at(ahead.x, ahead.z) <= maxf(Horse.MAX_WADING if horse else MAX_WADING, now) or _is_bridged(ahead):
			return option
	return Vector3.ZERO


## Liegt dort ein Steg oder Deck über dem Wasser?
func _is_bridged(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 0.9)
	ray.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit["position"].y > region.data.height_at(at.x, at.z) + region.data.water_depth_at(at.x, at.z)


func _snow_depth() -> float:
	return region.terrain.snow_depth_at(global_position.x, global_position.z) if region and not region.underground else 0.0


func _snow_factor() -> float:
	var depth := _snow_depth()
	if depth <= 0.0:
		return 1.0
	var factor := SnowTracks.speed_factor(depth, region.snow.tracks.compression_at(Vector2(global_position.x, global_position.z)))
	return lerpf(factor, 1.0, 0.7) if has_snowshoes and not horse else factor


func _keep_in_bounds() -> void:
	var limit := RegionData.PLAY_RADIUS
	global_position.x = clampf(global_position.x, -limit, limit)
	global_position.z = clampf(global_position.z, -limit, limit)
