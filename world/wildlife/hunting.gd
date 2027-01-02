class_name Hunting
extends Node3D
## Gewehr und Axt: Zielen (rechte Maustaste), Schießen und Schlagen (linke), Beute ausnehmen.

signal message(text: String)
signal shot
signal reloaded
signal struck
signal hurt
signal progress_worth_saving

const RANGE := 190.0
const DAMAGE := 65.0
const CHEST_BONUS := 60.0
const RELOAD_SECONDS := 1.5
const STRIKE_REACH := 2.6
const STRIKE_SECONDS := 0.8
const HARVEST_SECONDS := 2.2
const BITE := 11.0
## Drehung des Körpers beim Zielen (Bogenmaß)
const STANCE := 0.6
const _HARSHNESS: Array[float] = [0.6, 1.0, 1.35]

var state: GameState
var region: CreekRegion
var wildlife: Wildlife
## Leute in einem Gefecht, die ein Schuss treffen kann.
var battles: Battles
## Liefert, ob die Figur gerade handeln darf (kein Fenster, keine Arbeit).
var is_free := Callable()
var is_aiming := false
## Sekunden seit dem letzten Biss.
var since_bite := 999.0

var _rifle: Node3D
var _load := 0.0
var _strike := 0.0
var _harvest := 0.0
var _prey: Animal
var _kick := 0.0
var _time := 0.0
var _was_captured := false
var _flash := OmniLight3D.new()


func setup(new_region: CreekRegion, new_state: GameState, new_wildlife: Wildlife) -> void:
	region = new_region
	state = new_state
	wildlife = new_wildlife
	wildlife.harvested.connect(start_harvest)
	wildlife.bitten.connect(wound)
	_rifle = Node3D.new()
	add_child(_rifle)
	Props.spawn("rifle", _rifle)
	_flash.light_color = Color(1.0, 0.75, 0.4)
	_flash.omni_range = 9.0
	_flash.visible = false
	add_child(_flash)


func is_busy() -> bool:
	return _harvest > 0.0


func can_shoot() -> bool:
	return is_aiming and _load <= 0.0 and state.backpack.has("cartridges")


## 0 = bereit, 1 = gerade geschossen.
func _reload_seconds() -> float:
	return RELOAD_SECONDS * (Luxury.RELOAD_FACTOR if Luxury.has(state, "fine_rifle") else 1.0)


func reload_share() -> float:
	return _load / _reload_seconds()


func start_harvest(animal: Animal) -> void:
	_prey = animal
	_harvest = HARVEST_SECONDS
	var way := animal.global_position - region.player.global_position
	region.player.work_facing = atan2(way.x, way.z)
	region.player.model.set_pose("warm")


## Schuss entlang der Kamera. Liefert das getroffene Tier oder null.
func shoot() -> Animal:
	if not state.backpack.has("cartridges"):
		message.emit("Keine Patronen mehr. Das Kaufhaus in Dawson hat welche.")
		return null
	state.backpack.remove("cartridges")
	_load = _reload_seconds()
	_kick = 1.0
	shot.emit()
	var camera := region.camera_rig.camera
	var from := camera.global_position
	var way := -camera.global_basis.z
	var animal := aim_at(from, way)
	var died := false
	if battles and battles.is_active():
		var front := minf(_free_distance(from, way), from.distance_to(animal.global_position) if animal else INF)
		var fighter := battles.aim_at(from, way, front)
		if fighter:
			battles.take_hit(fighter)
			return null
	if animal:
		died = animal.hit(DAMAGE + (CHEST_BONUS if _hits_chest(animal, from, way) else 0.0))
		if died:
			message.emit("%s erlegt." % animal.info["name"])
	wildlife.alarm(region.player.global_position, died and animal.kind == "wolf")
	return animal


## Erstes Tier auf der Linie, das nicht hinter Gelände oder Häusern steht.
func aim_at(from: Vector3, way: Vector3) -> Animal:
	var limit := _free_distance(from, way)
	var best: Animal = null
	for animal in wildlife.animals:
		if animal.mood == "dead":
			continue
		var line := animal.body_line()
		var pair := Geometry3D.get_closest_points_between_segments(from, from + way * RANGE, line[0], line[1])
		var distance := from.distance_to(pair[0])
		# Auf große Entfernung etwas nachsichtiger, sonst entscheidet ein Bildpunkt.
		if pair[0].distance_to(pair[1]) < float(animal.info["radius"]) + distance * 0.0025 and distance < limit + 0.5 and _sees(from, pair[0]):
			best = animal
			limit = distance
	return best


## So weit fliegt eine Kugel, bis ein Haus, ein Baum oder der Boden sie aufhält.
func _free_distance(from: Vector3, way: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(from + way * 1.2, from + way * RANGE)
	ray.exclude = [region.player.get_rid()]
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	return RANGE if wall.is_empty() else from.distance_to(wall["position"])


## Schlag aus der Nähe gegen das nächste Tier.
func strike() -> void:
	_strike = STRIKE_SECONDS
	struck.emit()
	var player := region.player
	for animal in wildlife.animals:
		if animal.mood != "dead" and animal.global_position.distance_to(player.global_position) < STRIKE_REACH:
			var way := animal.global_position - player.global_position
			player.model.rotation.y = atan2(way.x, way.z)
			if animal.hit(45.0 if state.backpack.has("axe") else 14.0):
				message.emit("%s erlegt." % animal.info["name"])
			return


func _process(delta: float) -> void:
	if state == null:
		return
	_time += delta
	since_bite += delta
	var player := region.player
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _was_captured
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var free: bool = is_free.is_valid() and is_free.call() and _harvest <= 0.0
	var armed := state.backpack.has("rifle")
	var aim := free and armed and captured and Input.is_action_pressed("aim")
	if aim != is_aiming:
		set_aiming(aim)
	if free and captured and Input.is_action_just_pressed("shoot"):
		if is_aiming and _load <= 0.0:
			shoot()
		elif not is_aiming and _strike <= 0.0 and wildlife.hunters() > 0:
			strike()
	var before := _load
	_load = maxf(0.0, _load - delta)
	if before > 0.9 and _load <= 0.9:
		reloaded.emit()
	_kick = maxf(0.0, _kick - delta * 4.0)
	_flash.visible = _kick > 0.75
	if is_aiming:
		# Seitlich stehen wie ein Schütze: linke Schulter vor, Blick zum Ziel.
		player.aim_yaw = region.camera_rig.yaw + PI - STANCE
		player.model.head_turn = lerpf(player.model.head_turn, STANCE, 1.0 - exp(-8.0 * delta))
		# Atem und kalte Hände lassen den Lauf wandern.
		var sway := 0.0022 + 0.010 * state.vitals.shaking() + 0.006 * clampf(player.ground_speed(), 0.0, 1.5)
		region.camera_rig.sway = Vector2(sin(_time * 1.1), cos(_time * 1.7) * 0.7) * sway + Vector2(0, _kick * 0.03)
	if _strike > 0.0:
		_strike -= delta
		player.model.hand_sway = Vector2(0, sin((1.0 - _strike / STRIKE_SECONDS) * PI) * 1.6) if _strike > 0.0 else Vector2.ZERO
	if _harvest > 0.0:
		_work(delta)
	_place_rifle(armed)


func set_aiming(value: bool) -> void:
	is_aiming = value
	region.camera_rig.is_aiming = value
	region.camera_rig.sway = Vector2.ZERO
	region.player.aim_yaw = NAN
	region.player.model.head_turn = 0.0
	region.player.model.set_pose("aim" if value else ("ride" if region.player.horse else "stand"))


func _work(delta: float) -> void:
	_harvest -= delta
	region.player.model.hand_sway = Vector2(sin(_harvest * 9.0) * 0.12, cos(_harvest * 9.0) * 0.10)
	if _harvest > 0.0:
		return
	region.player.model.hand_sway = Vector2.ZERO
	region.player.model.set_pose("stand")
	region.player.work_facing = NAN
	if not is_instance_valid(_prey):
		return
	var words: Array[String] = []
	var left := false
	for id: String in _prey.info["gives"]:
		var amount: int = _prey.info["gives"][id]
		while amount > 0 and not state.backpack.can_add(id, amount):
			amount -= 1
			left = true
		if amount > 0:
			state.backpack.add(id, amount)
			words.append("%d × %s" % [amount, Backpack.info(id)["name"]])
	message.emit(("+ " + ", ".join(words) if words else "Dein Rucksack ist voll.") + (" (der Rest war zu schwer)" if left and words else ""))
	if words:
		wildlife.remove_animal(_prey)
		state.stats["hunted"] = int(state.stats.get("hunted", 0)) + 1
		progress_worth_saving.emit()


## Biss oder Streifschuss.
func wound(power: float) -> void:
	since_bite = 0.0
	state.vitals.health = maxf(0.0, state.vitals.health - BITE * power * _HARSHNESS[state.difficulty])
	hurt.emit()


## Getroffen wird die vordere Hälfte des Rumpfs.
func _hits_chest(animal: Animal, from: Vector3, way: Vector3) -> bool:
	var line := animal.body_line()
	var pair := Geometry3D.get_closest_points_between_segments(from, from + way * RANGE, line[0], line[1])
	return pair[1].distance_to(line[1]) < pair[1].distance_to(line[0])


## Weit weg gibt es keine Kollision mit dem Boden, daher Höhen entlang der Linie prüfen.
func _sees(from: Vector3, to: Vector3) -> bool:
	var steps := int(from.distance_to(to) / 4.0)
	for i in range(1, steps):
		var point := from.lerp(to, float(i) / steps)
		if point.y < region.data.height_at(point.x, point.z):
			return false
	return true


func _place_rifle(armed: bool) -> void:
	_rifle.visible = armed
	if not armed:
		return
	var model := region.player.model
	if is_aiming:
		var way := -region.camera_rig.camera.global_basis.z
		var shoulder := model.bone_transform("UpperArm_R").origin
		var right := way.cross(Vector3.UP).normalized()
		_rifle.global_transform = Transform3D(Basis.looking_at(-way), shoulder - right * 0.10 + Vector3.UP * 0.07 + way * (0.52 - _kick * 0.07))
		# Die Hände liegen am Kolbenhals und unter dem Vorderschaft.
		model.grip("R", _rifle.global_transform * Vector3(0, -0.06, -0.24))
		model.grip("L", _rifle.global_transform * Vector3(0, -0.07, 0.08))
		_flash.global_position = _rifle.global_transform * Vector3(0, 0, 0.9)
	else:
		# Quer über den Rücken gehängt.
		var facing := model.global_basis.orthonormalized()
		var chest := model.bone_transform("Chest").origin
		var tilt := facing * Basis(Vector3.BACK, -0.55) * Basis(Vector3.RIGHT, -PI / 2.0) * Basis(Vector3.BACK, PI / 2.0)
		_rifle.global_transform = Transform3D(tilt, chest - facing.z * 0.20 + facing.y * 0.05)
