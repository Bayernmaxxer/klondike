class_name Fishing
extends Node3D
## Angeln vom Ufer oder aus dem Kanu: Rute, Schnur und Schwimmer, Ablauf nach FishRun.

signal message(text: String)
signal started(run: FishRun)
signal ended
signal bitten
signal landed
signal progress_worth_saving

const MIN_DEPTH := 0.45
## Ab dieser Tiefe gilt das Wasser als Fluss.
const RIVER_DEPTH := 1.5
const CAST := [3.5, 4.5, 5.5]

## Löcher im Eis, in denen man auch ohne offenes Wasser angeln kann.
var holes: Array[Vector3] = []
var run: FishRun

var _region: CreekRegion
var _state: GameState
var _random := RandomNumberGenerator.new()
var _float := MeshInstance3D.new()
var _rod := MeshInstance3D.new()
var _line := MeshInstance3D.new()
var _spot := Vector3.ZERO
var _time := 0.0
var _phase := -1


func setup(region: CreekRegion, state: GameState) -> void:
	_region = region
	_state = state
	_random.randomize()
	var ball := SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.14
	_add(_float, ball, Color(0.72, 0.12, 0.07))
	_add(_rod, _stick(0.014, 2.3, 0.006), Color(0.36, 0.25, 0.15))
	_add(_line, _stick(0.004, 1.0, 0.004), Color(0.75, 0.74, 0.70))
	hide()


func is_busy() -> bool:
	return run != null


func options() -> Array[Dictionary]:
	if not _state.backpack.has("fishing_line") or _region.underground or not find_water().is_finite():
		return []
	return [{"text": "Angeln" if holes.is_empty() else "Im Eis angeln", "call": start}]


## Tiefes Wasser in Wurfweite, am liebsten in Blickrichtung. INF, wenn es keines gibt.
func find_water() -> Vector3:
	var here := _region.player.global_position
	for hole in holes:
		if Vector2(hole.x - here.x, hole.z - here.z).length() < 2.6:
			return hole
	var facing := _region.player.model.global_rotation.y
	for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.3, -1.3, 1.9, -1.9, 2.5, -2.5, PI]:
		for reach: float in CAST:
			var at := here + Vector3(sin(facing + turn), 0, cos(facing + turn)) * reach
			var depth := _region.data.water_depth_at(at.x, at.z)
			if depth >= MIN_DEPTH and maxf(absf(at.x), absf(at.z)) < RegionData.PLAY_RADIUS + 5.0:
				at.y = _region.data.height_at(at.x, at.z) + depth
				if absf(at.y - here.y) < 3.0:
					return at
	return Vector3.INF


func start() -> void:
	_spot = find_water()
	if not _spot.is_finite():
		return
	var river := _region.data.water_depth_at(_spot.x, _spot.z) > RIVER_DEPTH
	var sun := _state.clock.sun()
	run = FishRun.new(_random, river, caught_today(), 1.0 - smoothstep(0.05, 0.35, absf(sun)), _region.vegetation.is_sea_ice)
	_phase = -1
	var player := _region.player
	player.work_facing = atan2(_spot.x - player.global_position.x, _spot.z - player.global_position.z)
	if player.canoe == null:
		player.model.set_pose("counter")
	show()
	started.emit(run)


func stop() -> void:
	if run == null:
		return
	run = null
	hide()
	var player := _region.player
	player.work_facing = NAN
	if player.canoe == null:
		player.model.set_pose("stand")
	ended.emit()


func caught_today() -> int:
	var note: String = _state.flags.get("fished", "")
	return int(note.get_slice(":", 1)) if note.get_slice(":", 0) == str(_state.clock.day()) else 0


func text() -> String:
	match run.phase if run else -1:
		FishRun.WAIT:
			return ("Warte, bis der Schwimmer untertaucht." if caught_today() < FishRun.DAILY else "Hier beißt heute kaum noch etwas.") + "\n[F]  einpacken"
		FishRun.BITE:
			return "Jetzt!  [E]"
		FishRun.FIGHT:
			return "[E] halten: einholen.  Loslassen, bevor die Schnur reißt.\n[F]  aufgeben"
	return ""


func _process(delta: float) -> void:
	if run == null:
		return
	_time += delta
	run.update(Input.is_action_pressed("use"), delta)
	if run.phase != _phase:
		if run.phase == FishRun.BITE:
			bitten.emit()
		elif run.phase == FishRun.WAIT and _phase == FishRun.BITE:
			message.emit("Zu spät. Er ist weg.")
		_phase = run.phase
	_show_tackle()
	if run.is_over():
		_finish()


func _finish() -> void:
	var kind := run.kind
	var won := run.phase == FishRun.LANDED
	var reason := run.reason
	stop()
	if not won:
		message.emit(reason)
		return
	_state.flags["fished"] = "%d:%d" % [_state.clock.day(), caught_today() + 1]
	_state.stats["fish"] = _state.stats.get("fish", 0) + 1
	if _state.backpack.add(kind):
		message.emit("%s gefangen!" % Backpack.info(kind)["name"])
	else:
		message.emit("%s gefangen, aber dein Rucksack ist voll. Du lässt den Fisch wieder frei." % Backpack.info(kind)["name"])
	landed.emit()
	progress_worth_saving.emit()


func _show_tackle() -> void:
	var player := _region.player
	var hands := player.model.hands()
	var ahead := Vector3(_spot.x - hands.x, 0, _spot.z - hands.z).normalized()
	var bend := 0.0
	var at := _spot
	match run.phase:
		FishRun.WAIT:
			at.y += sin(_time * 2.1) * 0.012
		FishRun.BITE:
			at.y -= 0.07 + absf(sin(_time * 17.0)) * 0.06
		FishRun.FIGHT:
			bend = run.tension * 0.35
			at = (player.global_position + ahead * 1.4).lerp(_spot, run.distance)
			at += ahead.cross(Vector3.UP) * sin(_time * 2.7) * 0.5 * run.distance
			at.y = _spot.y - 0.05
	var tip := hands + (ahead * cos(0.75 - bend) + Vector3.UP * sin(0.75 - bend)) * 2.2
	_float.global_position = at
	_lay(_rod, hands - (tip - hands).normalized() * 0.25, tip, 2.45 / 2.3)
	_lay(_line, tip, at, tip.distance_to(at))


func _lay(part: MeshInstance3D, from: Vector3, to: Vector3, stretch: float) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	part.global_transform = Transform3D(Basis(side, up * stretch, side.cross(up)), (from + to) * 0.5)


func _stick(radius: float, length: float, tip: float) -> CylinderMesh:
	var stick := CylinderMesh.new()
	stick.bottom_radius = radius
	stick.top_radius = tip
	stick.height = length
	stick.radial_segments = 5
	stick.rings = 0
	return stick


func _add(part: MeshInstance3D, mesh: Mesh, color: Color) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.8
	part.mesh = mesh
	part.material_override = paint
	add_child(part)
