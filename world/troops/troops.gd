class_name Troops
extends Node3D
## Die Mannschaften in Fort und Feldlager: eine Kolonne exerziert, Posten stehen Wache, Reiter drehen ihre Runden.
## Aufstellung in data/troops/troops.json. Die Soldaten sind leichte Figuren, den Gleichschritt macht der Shader.

const FILE := "res://data/troops/troops.json"
const PACE := 1.25
## So weit kommt ein Soldat mit zwei Schritten.
const STRIDE := 1.5
const ROW_GAP := 1.7
const FILE_GAP := 1.05
const CORNER := 5.0
const DRILL_SECONDS := 46.0
const REST_SECONDS := 14.0
const VIEW := 420.0
const RIDER_VIEW := 190.0
const TROT := 2.6
const KINDS: Array[String] = ["man_old", "man_dark", "man_heavy", "player"]
const COATS: Array[Color] = [Color(1.5, 1.35, 1.2), Color(0.8, 0.72, 0.68), Color(1.9, 1.6, 1.3), Color(1.1, 0.9, 0.75)]

static var _data := {}

## Je Truppe: Kolonne, Posten, Reiter.
var companies: Array[Dictionary] = []

var _region: CreekRegion
var _state: GameState


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


## Uniform für eine volle Figur, passend zur Kolonne.
static func uniform(coat: String, trousers: String, number: int) -> Dictionary:
	return {
		"hair": ["3a2a1c", "6b4a2c", "1e1713", "8a6a44"][number % 4], "beard": [0.1, 0.5, 0.25, 0.0][number % 4], "head": "hat",
		"hat": "6d563c", "coat": coat, "trousers": trousers, "wear_coat": true, "mittens": true}


func setup(region: CreekRegion, state: GameState) -> void:
	_region = region
	_state = state
	for info: Dictionary in data().get(region.id, []):
		_add_company(info)


## Exerziert wird morgens und nachmittags, aber nicht im Sturm.
static func is_drill_time(hour: float) -> bool:
	return hour >= 7.0 and hour < 12.0 or hour >= 13.0 and hour < 19.0


## Ort und Richtung auf einem Rechteck mit runden Ecken, gemessen vom Anfang der langen Seite.
static func loop_at(center: Vector2, half: Vector2, corner: float, along: float) -> Array[Vector2]:
	var straight := (half - Vector2.ONE * corner) * 2.0
	var bend := corner * PI / 2.0
	along = fposmod(along, loop_length(half, corner))
	# Nach Osten, Süden, Westen, Norden. Jede Seite endet mit einer Ecke.
	for side in 4:
		var ahead: Vector2 = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][side]
		var out := Vector2(ahead.y, -ahead.x)
		var long := straight.x if side % 2 == 0 else straight.y
		var reach := half.y if side % 2 == 0 else half.x
		if along < long:
			return [center + out * reach + ahead * (along - long / 2.0), ahead]
		along -= long
		if along < bend:
			var turn := along / corner
			var middle := center + out * (reach - corner) + ahead * long / 2.0
			return [middle + (out * cos(turn) + ahead * sin(turn)) * corner, ahead * cos(turn) - out * sin(turn)]
		along -= bend
	return [center, Vector2.RIGHT]


static func loop_length(half: Vector2, corner: float) -> float:
	return 4.0 * (half.x + half.y - 2.0 * corner) + TAU * corner


func _add_company(info: Dictionary) -> void:
	var root := Node3D.new()
	root.name = String(info["id"]).to_pascal_case()
	add_child(root)
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/troops/soldier.gdshader")
	material.set_shader_parameter("coat", Color(info["coat"] as String))
	material.set_shader_parameter("trousers", Color(info["trousers"] as String))
	var center := Vector3(info["x"], _region.data.height_at(info["x"], info["z"]), info["z"])
	var company := {
		"info": info, "root": root, "center": center, "moved": 0.0, "time": 0.0, "walk": 0.0,
		"drill": _crowd(root, material, int(info["rows"]) * int(info["files"]), center),
		"guards": _crowd(root, material, (info["stand"] as Array).size(), center),
		"idle": _crowd(root, material, (info["day"] as Array).size(), center), "riders": []}
	_place(company["guards"], info["stand"])
	_place(company["idle"], info["day"])
	for i in int(info["riders"]):
		var rider := Rider.new()
		root.add_child(rider)
		rider.setup(KINDS[i % KINDS.size()], uniform(info["coat"], info["trousers"], i), COATS[i % COATS.size()])
		company["riders"].append(rider)
	companies.append(company)


func _crowd(root: Node3D, material: Material, count: int, center: Vector3) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	# Ohne eigene Farbe je Figur mischt der Browser-Renderer die Punktfarben falsch.
	many.use_colors = true
	var model: Node = (load("res://assets/props/soldier.glb") as PackedScene).instantiate()
	many.mesh = Props.meshes(model)[0].mesh
	model.free()
	many.instance_count = count
	for i in count:
		many.set_instance_color(i, Color.WHITE)
		many.set_instance_custom_data(i, Color(fposmod(i * 0.618 + 0.1, 1.0), 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.material_override = material
	node.custom_aabb = AABB(center - Vector3(75, 20, 75), Vector3(150, 40, 150))
	root.add_child(node)
	return many


func _place(crowd: MultiMesh, spots: Array) -> void:
	for i in spots.size():
		crowd.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(spots[i][2])), _floor(spots[i][0], spots[i][1])))


func _floor(x: float, z: float) -> Vector3:
	return Vector3(x, _region.data.height_at(x, z) + _region.terrain.snow_depth_at(x, z) * 0.6, z)


func _process(delta: float) -> void:
	if _region == null:
		return
	visible = not _region.underground
	if not visible:
		return
	var here := _region.player.global_position
	var busy := is_drill_time(_state.clock.hour())
	for company in companies:
		var distance := here.distance_to(company["center"])
		(company["root"] as Node3D).visible = distance < VIEW
		if distance < VIEW:
			_drill(company, busy, here, delta)
			_ride(company, busy, here, delta)


func _drill(company: Dictionary, busy: bool, here: Vector3, delta: float) -> void:
	var info: Dictionary = company["info"]
	var crowd: MultiMesh = company["drill"]
	crowd.visible_instance_count = -1 if busy else 0
	(company["idle"] as MultiMesh).visible_instance_count = -1 if busy else 0
	if not busy:
		return
	company["time"] = fposmod(company["time"] + delta, DRILL_SECONDS + REST_SECONDS)
	var blocked := false
	var center := Vector2(info["x"], info["z"])
	var half := Vector2(info["half"][0], info["half"][1])
	var flat := Vector2(here.x, here.z)
	var files: int = info["files"]
	for i in crowd.instance_count:
		var along: float = company["moved"] - float(i / files) * ROW_GAP
		var spot := loop_at(center, half, CORNER, along)
		var at := spot[0] + Vector2(spot[1].y, -spot[1].x) * (i % files - (files - 1) / 2.0) * FILE_GAP
		# Wer im Weg steht, hält die Kolonne an.
		var to := flat - at
		blocked = blocked or (to.length() < 2.0 and to.dot(spot[1]) > 0.0)
		crowd.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(spot[1].x, spot[1].y)), _floor(at.x, at.y)))
		crowd.set_instance_custom_data(i, Color(fposmod(i * 0.618 + 0.1, 1.0), company["walk"], fposmod(company["moved"] / STRIDE, 1.0)))
	var goal := 0.0 if blocked or company["time"] > DRILL_SECONDS else 1.0
	company["walk"] = move_toward(company["walk"], goal, delta * (5.0 if blocked else 2.2))
	company["moved"] += PACE * float(company["walk"]) * delta


func _ride(company: Dictionary, busy: bool, here: Vector3, delta: float) -> void:
	var info: Dictionary = company["info"]
	var track: Dictionary = info["ride"]
	var half := Vector2(track["half"][0], track["half"][1])
	company["ridden"] = company.get("ridden", 0.0) + TROT * delta
	var riders: Array = company["riders"]
	for i in riders.size():
		var rider: Rider = riders[i]
		# Zwei reiten hintereinander, der Rest ist ein Stück weiter.
		var spot := loop_at(Vector2(track["x"], track["z"]), half, track["corner"], company["ridden"] - i * 4.2 - (i / 2) * 60.0)
		var at := Vector3(spot[0].x, 0, spot[0].y)
		rider.visible = busy and at.distance_to(Vector3(here.x, 0, here.z)) < RIDER_VIEW
		if not rider.visible:
			continue
		rider.global_position = _floor(at.x, at.z)
		rider.rotation.y = atan2(spot[1].x, spot[1].y)
		rider.advance(TROT, delta)
