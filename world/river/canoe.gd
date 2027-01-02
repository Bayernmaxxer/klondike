class_name Canoe
extends Node3D
## Das Kanu: liegt am Ufer oder trägt die Figur. Beim Paddeln bewegt Player sich selbst und das Kanu folgt.

signal message(text: String)
signal boarded
signal stroked
signal progress_worth_saving

const PRICE := 1800
const CRUISE := 2.9
const HARD := 4.3
## So viel Wasser braucht es unter dem Kiel.
const MIN_DEPTH := 0.3
## So weit reicht der Schritt an Land.
const STEP := 5.5
const CURRENT := 0.25
## Hier liegt es, bevor es jemand nimmt: am Ufer vor Tr'ochëk.
const HOME_X := -121.0

var is_boarded := false
var interactable: Interactable

var _region: CreekRegion
var _state: GameState
var _paddle := Node3D.new()
var _body := StaticBody3D.new()
var _stroke := 0.0
var _side := 1.0
var _strokes := 0
var _time := 0.0


func setup(region: CreekRegion, state: GameState) -> void:
	_region = region
	_state = state
	Props.spawn("canoe", self)
	add_child(_paddle)
	Props.spawn("paddle", _paddle)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 0.6, 4.4)
	shape.shape = box
	shape.position.y = 0.1
	_body.add_child(shape)
	add_child(_body)
	interactable = Interactable.new(Vector3.INF, 4.2, _options)
	if is_owned():
		global_position = Vector3(_state.canoe["x"], 0, _state.canoe["z"])
		rotation.y = _state.canoe["turn"]
	else:
		global_position = _home()
		rotation.y = PI / 2.0
	global_position.y = surface(global_position)
	_rest_paddle()
	if is_owned() and _state.canoe.get("aboard", false):
		board()


func is_owned() -> bool:
	return not _state.canoe.is_empty()


func take() -> void:
	_remember()
	_state.changed.emit()


## Gefundenes Kanu: liegt danach im nächsten tiefen Wasser.
func claim(at: Vector3) -> void:
	var best := _home()
	var nearest := INF
	for dz in range(-120, 121, 2):
		for dx in range(-40, 41, 4):
			var spot := Vector3(at.x + dx, 0, at.z + dz)
			var away := Vector2(dx, dz).length()
			if away < nearest and maxf(absf(spot.x), absf(spot.z)) < RegionData.PLAY_RADIUS and _region.data.water_depth_at(spot.x, spot.z) > 0.45:
				nearest = away
				best = spot
	global_position = Vector3(best.x, surface(best), best.z)
	take()


func surface(at: Vector3) -> float:
	return _region.data.height_at(at.x, at.z) + _region.data.water_depth_at(at.x, at.z)


func _home() -> Vector3:
	for z in range(860, 920):
		if _region.data.water_depth_at(HOME_X, z) > 0.45:
			return Vector3(HOME_X, 0, z)
	return Vector3(HOME_X, 0, 890)


func _options() -> Array[Dictionary]:
	if is_boarded:
		var land := landing()
		return [{"text": "Aussteigen", "call": leave, "enabled": land.is_finite(), "note": "" if land.is_finite() else "Zum Aussteigen musst du näher ans Ufer."}]
	if not is_owned():
		return [{"text": "Das Kanu ansehen", "call": func() -> void: message.emit("Birkenrinde, mit Fichtenwurzeln genäht. Es gehört Elias in Tr'ochëk.")}]
	return [{"text": "Einsteigen", "call": board}]


func board() -> void:
	var player := _region.player
	if player.horse or is_boarded:
		return
	is_boarded = true
	_body.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(global_position.x, surface(global_position), global_position.z)
	player.board(self)
	player.reset_physics_interpolation()
	boarded.emit()


## Nächste Stelle, an der die Figur an Land treten kann, sonst INF.
func landing() -> Vector3:
	var here := _region.player.global_position
	var reach := 1.4
	while reach <= STEP:
		for i in 20:
			var at := here + Vector3(sin(i * TAU / 20.0), 0, cos(i * TAU / 20.0)) * reach
			if _region.data.water_depth_at(at.x, at.z) < 0.2 and maxf(absf(at.x), absf(at.z)) < RegionData.PLAY_RADIUS:
				at.y = _region.data.height_at(at.x, at.z)
				if absf(at.y - here.y) < 1.7:
					return at
		reach += 0.6
	return Vector3.INF


func leave() -> void:
	var land := landing()
	if is_boarded and land.is_finite():
		drop(land)


## Setzt die Figur ab, notfalls auch ohne Ufer in der Nähe.
func drop(at := Vector3.INF) -> void:
	if not is_boarded:
		return
	var player := _region.player
	is_boarded = false
	player.disembark()
	if at.is_finite():
		player.global_position = at + Vector3.UP * 0.15
	player.reset_physics_interpolation()
	_body.process_mode = Node.PROCESS_MODE_INHERIT
	_rest_paddle()
	_remember()
	progress_worth_saving.emit()


func _remember() -> void:
	_state.canoe = {"x": snappedf(global_position.x, 0.01), "z": snappedf(global_position.z, 0.01), "turn": snappedf(rotation.y, 0.01), "aboard": is_boarded}


## Vor dem Speichern: Stand während der Fahrt festhalten.
func note() -> void:
	if is_boarded:
		_remember()


func _physics_process(delta: float) -> void:
	if _region == null:
		return
	_time += delta
	var player := _region.player
	if is_boarded:
		global_position = player.global_position
		rotation.y = player.heading
		_row(player.ground_speed(), delta)
	else:
		global_position.y = surface(global_position) + sin(_time * 1.1) * 0.012
	rotation.z = sin(_time * 0.9) * 0.018 + _side * _stroke_force() * 0.03
	rotation.x = sin(_time * 0.7 + 1.0) * 0.010
	interactable.position = player.global_position if is_boarded else global_position
	visible = not _region.underground and (is_boarded or global_position.distance_to(player.global_position) < 260.0)


func _stroke_force() -> float:
	return maxf(0.0, sin(_stroke * TAU)) if is_boarded else 0.0


## Paddelschlag: eintauchen, ziehen, ausheben. Nach vier Schlägen wechselt die Seite.
func _row(speed: float, delta: float) -> void:
	var player := _region.player
	var working := player.wants_to_paddle
	var before := _stroke
	if working or _stroke > 0.02:
		_stroke = fposmod(_stroke + delta * (0.95 if speed > CRUISE + 0.3 else 0.72), 1.0)
		if _stroke < before:
			_strokes += 1
			if _strokes % 4 == 0:
				_side = -_side
			if not working:
				_stroke = 0.0
		if before < 0.12 and _stroke >= 0.12:
			stroked.emit()
	var model := player.model
	var swing := cos(_stroke * TAU) if _stroke > 0.0 else 0.2
	model.hand_sway = Vector2(_side * 0.10, swing * 0.28)
	var hands := model.hands()
	_paddle.global_position = hands + global_basis.x * _side * 0.33 + Vector3.UP * (0.06 - 0.14 * _stroke_force())
	_paddle.global_basis = global_basis.orthonormalized() * Basis(Vector3.BACK, _side * 0.48) * Basis(Vector3.RIGHT, -swing * 0.55)


func _rest_paddle() -> void:
	_stroke = 0.0
	_paddle.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.06), Vector3(0.14, 0.17, 0.2))
