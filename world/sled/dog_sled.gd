class_name DogSled
extends Node3D
## Das eigene Hundegespann: sechs Hunde, Leine und Schlitten. Beim Fahren bewegt Player sich selbst, der Schlitten folgt.

signal message(text: String)
signal barked(power: float)
signal journey_requested
signal progress_worth_saving

const PRICE := 9000
## Die Figur steht hinten auf den Kufen, so weit hinter der Mitte des Schlittens.
const STAND := 1.42
const COME_SPEED := 6.0
const CALL_RANGE := 90.0
const FIRST_PAIR := 2.9
const PAIR_GAP := 1.55
const COATS: Array[Color] = [Color(1.9, 1.85, 1.8), Color(1.0, 0.95, 0.9), Color(1.5, 1.15, 0.85), Color(0.75, 0.75, 0.8), Color(1.7, 1.6, 1.45), Color(1.2, 1.2, 1.25)]
const NAMES := "Rike, Bruno, Flocke, Kohle, Gerste und der Sture"

var is_ridden := false
var is_coming := false
var interactable: Interactable
var dogs: Array[AnimalModel] = []

var _region: CreekRegion
var _state: GameState
var _body := StaticBody3D.new()
var _load: Node3D
var _lines: Array[MeshInstance3D] = []
var _bend := 0.0
var _speed := 0.0
var _last_heading := 0.0
var _runner_gap := 0.0
var _bark_wait := 6.0
var _rest := 0.0
var _mood := 0.0
var _detour := 0.0


func setup(region: CreekRegion, state: GameState) -> void:
	_region = region
	_state = state
	_load = Props.spawn("dog_sled", self)
	for i in 6:
		var dog := AnimalModel.new()
		dog.kind = "dog"
		dog.tint = COATS[i]
		dog.size = 1.0 + 0.06 * sin(i * 2.4)
		dog.top_level = true
		add_child(dog)
		dog.stepped.connect(_paw.bind(i))
		dogs.append(dog)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.011
	rope.bottom_radius = 0.011
	rope.height = 1.0
	rope.radial_segments = 4
	rope.rings = 0
	rope.material = Props.material("Rope")
	for i in 9:
		var line := MeshInstance3D.new()
		line.mesh = rope
		line.top_level = true
		line.visibility_range_end = 60.0
		add_child(line)
		_lines.append(line)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 0.9, 2.6)
	shape.shape = box
	shape.position.y = 0.45
	_body.add_child(shape)
	add_child(_body)
	interactable = Interactable.new(Vector3.INF, 2.6, _options)
	_restore()


func is_owned() -> bool:
	return not _state.sled.is_empty()


func energy() -> float:
	return _state.sled.get("energy", 100.0)


func buy() -> void:
	_state.sled = {"energy": 100.0}
	_note()
	_state.changed.emit()


## Herrenloses Gespann in der Wildnis gefunden: Es steht ab jetzt dort und gehört der Figur.
func claim(at: Vector3, turn: float) -> void:
	global_position = at
	rotation = Vector3(0, turn, 0)
	_last_heading = turn
	_rest = 1.0
	_settle(0.1)
	buy()


## Wo das Gespann steht: am gemerkten Ort, nach einer Reise neben der Figur, sonst zum Verkauf bei Samuel.
func _restore() -> void:
	var at := Vector3.ZERO
	var turn := 0.0
	if _state.sled.has("x"):
		at = Vector3(_state.sled["x"], 0, _state.sled["z"])
		turn = _state.sled["turn"]
	elif is_owned():
		var here := Vector2(_region.data.places[0]["x"], _region.data.places[0]["z"])
		if _state.position.size() == 3:
			here = Vector2(_state.position[0], _state.position[1])
		var spot := _free_spot(here)
		at = Vector3(spot.x, 0, spot.y)
		turn = PI
	elif _region.is_home():
		var cabin := _region.town.building("cabin_c")
		at = cabin.to_global(Vector3(-9.5, 0, 9.6))
		turn = cabin.rotation.y + PI / 2.0
	else:
		process_mode = Node.PROCESS_MODE_DISABLED
		hide()
		interactable.position = Vector3.INF
		_body.process_mode = Node.PROCESS_MODE_DISABLED
		for part: Node3D in dogs + _lines:
			part.hide()
		return
	position = at
	rotation.y = turn
	_last_heading = turn
	_rest = 1.0
	_settle(1.0)
	if is_owned():
		_note()


## Platz für Schlitten und Hunde neben `here`: eben, trocken, ohne Bäume und Häuser.
func _free_spot(here: Vector2) -> Vector2:
	var best := here + Vector2(3.5, 0)
	var least := INF
	for i in 24:
		var at := here + Vector2.from_angle(i * TAU / 12.0) * (4.0 if i < 12 else 8.0)
		var cost := 0.0
		for step in 4:
			var spot := at - Vector2(0, step * 2.4)
			cost += absf(_region.data.height_at(spot.x, spot.y) - _region.data.height_at(here.x, here.y))
			cost += 20.0 if _region.data.water_depth_at(spot.x, spot.y) > 0.05 or _region.vegetation.nearest_tree(Vector3(spot.x, _region.data.height_at(spot.x, spot.y), spot.y), 1.6).is_finite() else 0.0
		if cost < least:
			least = cost
			best = at
	return best


func _note() -> void:
	_state.sled["x"] = snappedf(global_position.x, 0.01)
	_state.sled["z"] = snappedf(global_position.z, 0.01)
	_state.sled["turn"] = snappedf(rotation.y, 0.01)


## Vor dem Speichern: Ort während der Fahrt festhalten.
func note() -> void:
	if is_ridden:
		_note()


func _options() -> Array[Dictionary]:
	if is_ridden:
		return [{"text": "Absteigen", "call": leave, "note": DogTeam.mood(energy())}]
	if not is_owned():
		return [{"text": "Die Hunde ansehen", "call": func() -> void: message.emit("Sechs Hunde und ein Schlitten. Sie gehören noch Samuel Turner, frag ihn.")}]
	var found: Array[Dictionary] = [{"text": "Aufsteigen", "call": board, "note": DogTeam.mood(energy())}]
	var food := next_food()
	if food and energy() < 90.0:
		found.append({"text": "Hunde füttern (%s)" % Backpack.info(food)["name"], "call": feed})
	else:
		found.append({"text": "Hunde kraulen", "call": pet})
	found.append({"text": "Weite Reise", "call": func() -> void: journey_requested.emit()})
	return found


## Das billigste Futter im Rucksack oder "".
func next_food() -> String:
	for id: String in DogTeam.FOOD:
		if _state.backpack.has(id):
			return id
	return ""


func feed() -> void:
	var food := next_food()
	if food.is_empty() or not _state.backpack.remove(food):
		return
	_state.sled["energy"] = DogTeam.feed(energy(), food)
	barked.emit(0.6)
	message.emit("Sechs Hunde, ein Atemzug, weg. " + DogTeam.mood(energy()))
	progress_worth_saving.emit()


func pet() -> void:
	barked.emit(0.35)
	message.emit(["%s. Alle wollen zuerst." % NAMES, "Flocke lehnt sich an dein Bein. Sie ist schwerer, als sie aussieht.", "Der Sture tut, als würde er dich nicht kennen. Sein Schwanz verrät ihn."].pick_random())


func board() -> void:
	var player := _region.player
	if player.horse or player.canoe or is_ridden or not is_owned():
		return
	if player.load_factor < 1.0:
		message.emit("Mit der Last auf dem Rücken kommst du nicht auf die Kufen.")
		return
	is_ridden = true
	_state.flags["mount"] = "sled"
	is_coming = false
	_speed = 0.0
	_body.process_mode = Node.PROCESS_MODE_DISABLED
	var at := global_position - global_basis.z * STAND
	player.global_position = Vector3(at.x, _region.terrain.top_at(at.x, at.z) + 0.05, at.z)
	player.board_sled(self)
	_last_heading = player.heading
	player.reset_physics_interpolation()
	barked.emit(0.8)


func leave() -> void:
	if not is_ridden:
		return
	var player := _region.player
	is_ridden = false
	player.leave_sled()
	for option: Vector3 in [global_basis.x * 0.9, -global_basis.x * 0.9, -global_basis.z]:
		if not player.test_move(player.global_transform.translated(Vector3.UP * 0.25), option):
			player.global_position += option
			break
	player.reset_physics_interpolation()
	_body.process_mode = Node.PROCESS_MODE_INHERIT
	_note()
	progress_worth_saving.emit()


## Pfiff: Das Gespann kommt von allein.
func whistle() -> void:
	if not is_owned() or is_ridden:
		return
	var here := _region.player.global_position
	if _flat_distance(here) > CALL_RANGE:
		var behind := _region.camera_rig.global_basis.z
		var start := atan2(behind.x, behind.z)
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, PI]:
			var spot := here + Vector3(sin(start + turn), 0, cos(start + turn)) * 48.0
			if _region.data.water_depth_at(spot.x, spot.z) < 0.05 and maxf(absf(spot.x), absf(spot.z)) < RegionData.PLAY_RADIUS:
				global_position = Vector3(spot.x, 0, spot.z)
				rotation = Vector3(0, atan2(here.x - spot.x, here.z - spot.z), 0)
				_last_heading = rotation.y
				break
	is_coming = true
	barked.emit(0.5)


## Gewünschtes Tempo der Hunde an dieser Stelle.
func pace(run: bool, ahead: Vector3) -> float:
	var here := _region.player.global_position
	var front := here + ahead * 4.0
	var slope := (_region.data.height_at(front.x, front.z) - _region.data.height_at(here.x, here.z)) / 4.0
	return DogTeam.pace(run, energy(), _region.terrain.snow_depth_at(front.x, front.z), _region.snow.tracks.compression_at(Vector2(front.x, front.z)), slope)


func handle(side: float) -> Vector3:
	return global_transform * Vector3(side * 0.20, 1.07, -1.15)


func _physics_process(delta: float) -> void:
	if _region == null:
		return
	if is_ridden:
		var player := _region.player
		_speed = player.ground_speed()
		var ahead := Vector3(sin(player.heading), 0, cos(player.heading))
		position = player.global_position + ahead * STAND
		rotation.y = player.heading
		_state.sled["energy"] = DogTeam.spend(energy(), _speed, delta)
		_press_runners(ahead)
	elif is_coming:
		_come(delta)
	else:
		_speed = move_toward(_speed, 0.0, 4.0 * delta)
		if is_owned() and energy() < 100.0:
			_state.sled["energy"] = DogTeam.spend(energy(), 0.0, delta)
	_settle(delta)
	_bark_wait -= delta
	if _bark_wait <= 0.0:
		_bark_wait = randf_range(9.0, 26.0) if _speed < 1.0 else randf_range(14.0, 40.0)
		var away := _flat_distance(_region.player.global_position)
		if away < 45.0 and is_owned():
			barked.emit(0.4 * (1.0 - away / 45.0))
	interactable.position = _region.player.global_position if is_ridden else _nearest_part()


## Man kann überall am Gespann zugreifen, hinten am Schlitten wie vorn bei den Hunden.
func _nearest_part() -> Vector3:
	var here := _region.player.global_position
	var along := clampf((here - global_position).dot(Vector3(sin(rotation.y), 0, cos(rotation.y))), -1.4, FIRST_PAIR + PAIR_GAP * 2.0)
	var at := global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * along
	at.y = here.y if absf(at.y - here.y) < 2.0 else at.y
	return at


func _come(delta: float) -> void:
	var way := _region.player.global_position - global_position
	way.y = 0.0
	# Die Hunde halten vor der Figur, nicht erst der Schlitten.
	var left := way.length() - 3.4
	if left < 0.3:
		is_coming = false
		_note()
		progress_worth_saving.emit()
		return
	_speed = move_toward(_speed, minf(COME_SPEED, left * 0.9 + 0.6), 4.0 * delta)
	rotation.y = rotate_toward(rotation.y, atan2(way.x, way.z) + _steer(left), 1.9 * delta)
	position += Vector3(sin(rotation.y), 0, cos(rotation.y)) * _speed * delta
	_press_runners(Vector3(sin(rotation.y), 0, cos(rotation.y)))


func _steer(distance: float) -> float:
	var from := global_position + Vector3.UP * 0.9
	var space := get_world_3d().direct_space_state
	var blocked := func(angle: float) -> bool:
		var way := Vector3(sin(rotation.y + angle), 0, cos(rotation.y + angle))
		var ray := PhysicsRayQueryParameters3D.create(from, from + way * minf(7.0, distance + 1.0))
		ray.exclude = [_region.player.get_rid(), _body.get_rid()]
		return not space.intersect_ray(ray).is_empty()
	if blocked.call(0.0):
		_detour = 1.0 if not blocked.call(0.8) else -1.0
	else:
		_detour = move_toward(_detour, 0.0, 0.02)
	return _detour


## Schlitten auf den Schnee legen, Hunde im Bogen davor verteilen, Leinen spannen.
func _settle(delta: float) -> void:
	var heading := rotation.y
	var turned := wrapf(heading - _last_heading, -PI, PI)
	_last_heading = heading
	var curve := clampf(turned / maxf(_speed * delta, 0.02), -0.16, 0.16) if _speed > 0.4 else 0.0
	_bend = lerpf(_bend, curve, 1.0 - exp(-4.0 * delta))
	var ahead := Vector3(sin(heading), 0, cos(heading))
	var back := _top(position - ahead * 1.2)
	var front := _top(position + ahead * 1.2)
	var side := Vector3(ahead.z, 0, -ahead.x)
	var left := _top(position + side * 0.35)
	var right := _top(position - side * 0.35)
	position.y = (back + front) * 0.5
	rotation = Vector3(-atan2(front - back, 2.4), heading, clampf(atan2(left - right, 0.7), -0.35, 0.35) + _bend * _speed * 0.05)
	var resting := _speed < 0.2 and not is_ridden and not is_coming
	_rest = move_toward(_rest, 1.0 if resting else 0.0, delta * (0.12 if resting else 1.6))
	_mood -= delta
	var at := Vector2(position.x, position.z)
	var angle := heading
	var passed := 0.0
	var seen := _flat_distance(_region.player.global_position) < 220.0 and not _region.underground
	visible = seen
	var hitch := global_transform * Vector3(0, 0.44, 1.66)
	var knot := hitch
	for pair in 3:
		var goal := FIRST_PAIR + PAIR_GAP * pair
		while passed < goal:
			var step := minf(0.4, goal - passed)
			angle += _bend * step
			at += Vector2(sin(angle), cos(angle)) * step
			passed += step
		var way := Vector3(sin(angle), 0, cos(angle))
		var across := Vector3(way.z, 0, -way.x)
		var middle := Vector3(at.x, 0, at.y) - way * 0.55
		middle.y = _top(middle) + 0.44
		_stretch(pair, knot, middle, seen)
		knot = middle
		for s in 2:
			var i := pair * 2 + s
			var dog := dogs[i]
			var sway := sin(Time.get_ticks_msec() * 0.0011 + i * 2.1) * 0.05 * minf(_speed, 1.0)
			var spot := Vector3(at.x, 0, at.y) + across * ((0.42 if s == 0 else -0.42) + sway) + way * (0.10 * (i % 3) - 0.1)
			spot.y = _top(spot) - _region.terrain.snow_depth_at(spot.x, spot.z) * 0.45
			var slope := atan2(_top(spot + way * 0.4) - _top(spot - way * 0.4), 0.8)
			dog.visible = seen
			if not seen:
				continue
			dog.global_transform = Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, -slope), spot)
			dog.scale = Vector3.ONE * dog.size
			# Im Ruhelager rollen sich die meisten ein, der Leithund bleibt wach.
			dog.lying = _rest if i != 4 else 0.0
			if _mood <= 0.0:
				dog.head_turn = randf_range(-0.7, 0.7) if _speed < 0.5 else 0.0
				dog.head_down = 0.35 if randf() < 0.3 and _speed < 0.5 else 0.0
			dog.advance(_speed, delta)
			_stretch(3 + i, middle, spot + Vector3.UP * 0.54 - way * 0.46, seen)
	if _mood <= 0.0:
		_mood = randf_range(1.5, 5.0)


func _stretch(index: int, from: Vector3, to: Vector3, seen: bool) -> void:
	var line := _lines[index]
	line.visible = seen
	var up := to - from
	if not seen or up.length() < 0.02:
		return
	var side := up.cross(Vector3.RIGHT if absf(up.normalized().x) < 0.9 else Vector3.BACK).normalized()
	line.global_transform = Transform3D(Basis(side, up, side.cross(up).normalized()), (from + to) * 0.5)


func _top(at: Vector3) -> float:
	var depth := _region.terrain.snow_depth_at(at.x, at.z)
	return _region.data.height_at(at.x, at.z) + depth * 0.75


## Zwei glatte, durchgehende Spuren.
func _press_runners(ahead: Vector3) -> void:
	_runner_gap += _speed * get_physics_process_delta_time()
	if _runner_gap < 0.35:
		return
	_runner_gap = 0.0
	var side := Vector3(ahead.z, 0, -ahead.x)
	for s: float in [-0.27, 0.27]:
		var at := global_position + side * s - ahead * 0.4
		if _region.terrain.snow_depth_at(at.x, at.z) > 0.02:
			_region.snow.tracks.press(Vector2(at.x, at.z), Vector2(ahead.x, ahead.z), Vector2(0.055, 0.30), 0.85)


func _paw(side: String, foot: Vector3, index: int) -> void:
	if _flat_distance(_region.player.global_position) < 20.0 and (index < 2 or _speed > 6.0):
		_region.snow.step("dog%d%s" % [index, side], foot, Vector3(sin(rotation.y), 0, cos(rotation.y)), _speed * 0.45)


func _flat_distance(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()
