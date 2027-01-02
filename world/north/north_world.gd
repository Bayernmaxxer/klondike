class_name NorthWorld
extends Node3D
## Der hohe Norden: zwei Walfangschiffe im Eis, Schollen auf den Pressrücken, Angellöcher, Taktuks Hunde und die Rennstrecke.

signal message(text: String)
signal barked(power: float)

## Mitte und Name der eingefrorenen Schiffe. Das erste kann man betreten, es gehört zur Siedlung ("ship").
const SHIPS := [[Vector3(-10, 0, 190), "ELLEN MARSH"], [Vector3(40, 0, 330), "HARRIET COLE"]]
const HOLES: Array[Vector2] = [Vector2(78, 236), Vector2(66, 142), Vector2(236, 214)]
const RACE := "race"
## Wer so schnell ist, bekommt den vollen Preis.
const PAR_SECONDS := 150.0
const CELL := 256.0

## Löcher im Eis mit Wasser auf Höhe der Oberfläche.
var holes: Array[Vector3] = []
## Sekunden seit dem Start des Rennens, -1 = es läuft keins.
var race_time := -1.0

var _region: CreekRegion
var _state: GameState
var _quests: QuestLog
var _dogs: Array[AnimalModel] = []
var _gates: Array[Node3D] = []
var _last_step := -1
var _dog_wait := 0.0


func setup(region: CreekRegion, state: GameState, quests: QuestLog) -> void:
	_region = region
	_state = state
	_quests = quests
	_build_ice()
	for entry: Array in SHIPS:
		_build_ship(entry[0], entry[1])
	for at in HOLES:
		_build_hole(at)
	_build_dogs()
	_build_gates()
	_last_step = quests.step(RACE)
	quests.changed.connect(_follow_race)
	_follow_race()


func _process(delta: float) -> void:
	if _region == null:
		return
	visible = not _region.underground
	if race_time >= 0.0:
		race_time += delta
	_dog_wait -= delta
	var here := _region.player.global_position
	for dog in _dogs:
		var near := dog.global_position.distance_to(here) < 90.0
		dog.visible = near
		if not near:
			continue
		if _dog_wait <= 0.0:
			dog.head_turn = randf_range(-0.8, 0.8)
		dog.advance(0.0, delta)
	if _dog_wait <= 0.0:
		_dog_wait = randf_range(2.0, 6.0)
		var away := _dogs[0].global_position.distance_to(here)
		if away < 40.0 and randf() < 0.25:
			barked.emit(0.35 * (1.0 - away / 40.0))


## Zeit vom Starttor bis ins Ziel. Ohne Schlitten zählt der Lauf auch, nur gewinnt man damit nichts.
func _follow_race() -> void:
	var step := _quests.step(RACE)
	var last: int = QuestLog.data()[RACE]["steps"].size() - 1
	for i in _gates.size():
		_gates[i].visible = step >= 0 and step < last
	if step == _last_step:
		return
	if step == 1:
		race_time = 0.0
	elif step == last and _last_step == last - 1:
		# Nach dem Laden eines Spielstands mitten im Rennen fehlt die Startzeit.
		var seconds := race_time if race_time >= 0.0 else PAR_SECONDS * 2.0
		_state.flags["race_time"] = str(ceili(seconds))
		race_time = -1.0
		message.emit.call_deferred("Im Ziel nach %d:%02d Minuten! Taktuk hat mitgezählt." % [int(seconds) / 60, int(seconds) % 60])
	_last_step = step


## Schollen aus data.ice. Nach Feldern gebündelt, damit nur sichtbare gezeichnet werden.
func _build_ice() -> void:
	var fields := {}
	for block: Array in _region.data.ice:
		var key := Vector2i(floori(block[0] / CELL), floori(block[1] / CELL))
		if not fields.has(key):
			fields[key] = []
		fields[key].append(block)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.4
	var mesh := _block_mesh()
	mesh.surface_set_material(0, paint)
	for key: Vector2i in fields:
		var list: Array = fields[key]
		var middle := Vector3((key.x + 0.5) * CELL, 0, (key.y + 0.5) * CELL)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = list.size()
		for i in list.size():
			var block: Array = list[i]
			var size: float = block[2]
			var at := Vector3(block[0], _region.data.height_at(block[0], block[1]) + size * 0.12, block[1])
			var turned := Basis(Vector3.UP, block[3]) * Basis(Vector3.RIGHT, block[4])
			multi.set_instance_transform(i, Transform3D(turned.scaled_local(Vector3(size, size * 0.42, size * 0.8)), at - middle))
			if size > 0.8:
				Props.block(self, at, Vector3(size, size * 0.42, size * 0.8), turned.get_euler())
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.position = middle
		node.visibility_range_end = 620.0
		add_child(node)


## Eine kantige Scholle, oben Schnee, an den Seiten blaues Eis.
static func _block_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array[Vector2] = [Vector2(-0.55, -0.35), Vector2(-0.1, -0.58), Vector2(0.5, -0.42), Vector2(0.6, 0.2), Vector2(0.15, 0.55), Vector2(-0.48, 0.44)]
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var low_a := Vector3(a.x * 0.92, -0.5, a.y * 0.92)
		var low_b := Vector3(b.x * 0.92, -0.5, b.y * 0.92)
		var top_a := Vector3(a.x, 0.5, a.y)
		var top_b := Vector3(b.x, 0.5, b.y)
		for face: Array in [[Color(0.84, 0.87, 0.91), Vector3(0, 0.56, 0), top_a, top_b], [Color(0.42, 0.60, 0.70), top_a, low_a, low_b], [Color(0.50, 0.67, 0.76), top_a, low_b, top_b]]:
			tool.set_color(face[0])
			var normal: Vector3 = ((face[3] as Vector3) - face[1]).cross((face[2] as Vector3) - face[1]).normalized()
			tool.set_normal(normal)
			for k in 3:
				tool.add_vertex(face[k + 1])
	tool.index()
	return tool.commit()


func _build_ship(at: Vector3, title: String) -> void:
	var ship := Node3D.new()
	ship.name = title.to_pascal_case()
	add_child(ship)
	ship.position = at
	Props.spawn("whaler", ship)
	for side: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = title
		label.font = preload("res://ui/theme.tres").default_font
		label.font_size = 64
		label.pixel_size = 0.006
		label.modulate = Color(0.86, 0.80, 0.66)
		label.outline_size = 0
		label.shaded = true
		label.double_sided = false
		label.position = Vector3(side * 4.12, 3.12, -6.0)
		label.rotation.y = side * PI / 2.0
		label.visibility_range_end = 110.0
		ship.add_child(label)
	for part: Array in [[-13.5, 3.3, 7.0, 3.05], [-0.65, 3.85, 18.7, 2.8], [10.3, 3.1, 3.4, 3.02], [14.3, 1.7, 4.6, 3.45]]:
		Props.block(ship, Vector3(0, part[3] / 2.0 - 0.5, part[0]), Vector3(part[1] * 2.0, part[3] + 1.0, part[2]))
	Props.block(ship, Vector3(0, 4.3, -2.0), Vector3(6.1, 3.2, 17.0))
	Props.block(ship, Vector3(0, 4.2, -13.6), Vector3(6.6, 2.4, 6.0))
	# Schanzkleid am Vorschiff, mit Lücke an der Gangway
	Props.block(ship, Vector3(-3.1, 3.6, 10.4), Vector3(0.2, 1.4, 8.0), Vector3(0, 0.16, 0))
	Props.block(ship, Vector3(2.3, 3.7, 12.6), Vector3(0.2, 1.4, 4.6), Vector3(0, -0.35, 0))
	Props.block(ship, Vector3(3.5, 3.6, 7.4), Vector3(0.2, 1.4, 1.9))
	Props.block(ship, Vector3(0, 3.9, 14.9), Vector3(3.0, 1.4, 0.3))
	# Gangway und Podest
	var run := Vector2(7.8, 3.05)
	Props.block(ship, Vector3(5.9, run.y / 2.0, 5.2), Vector3(1.3, 0.12, run.length() + 0.3), Vector3(-atan2(run.y, run.x), 0, 0))
	Props.block(ship, Vector3(4.8, 2.96, 9.78), Vector3(3.8, 0.16, 1.4))
	for x: float in [5.2, 6.6]:
		Props.block(ship, Vector3(x, run.y / 2.0 + 0.5, 5.2 if x > 6.0 else 4.8), Vector3(0.08, 0.9, run.length() - (0.0 if x > 6.0 else 1.0)), Vector3(-atan2(run.y, run.x), 0, 0))
	Props.block(ship, Vector3(6.75, 3.6, 9.75), Vector3(0.1, 1.2, 1.7))
	Props.block(ship, Vector3(4.9, 3.6, 10.55), Vector3(3.6, 1.2, 0.1))


func _build_hole(at: Vector2) -> void:
	var top := _region.terrain.top_at(at.x, at.y)
	var node := Node3D.new()
	add_child(node)
	node.position = Vector3(at.x, top, at.y)
	holes.append(node.position)
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.02
	disc.radial_segments = 16
	disc.rings = 0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.02, 0.045, 0.06)
	dark.roughness = 0.08
	disc.material = dark
	water.mesh = disc
	water.position.y = 0.03
	node.add_child(water)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.40
	ring.outer_radius = 0.74
	ring.rings = 18
	ring.ring_segments = 7
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.80, 0.84, 0.89)
	ring.material = white
	rim.mesh = ring
	rim.scale.y = 0.6
	node.add_child(rim)
	Props.spawn("crate_a", node, Vector3(0.9, -0.05, -0.9), 0.6)


## Vier Hunde vor Taktuks Haus. Drei schlafen eingerollt, einer passt auf.
func _build_dogs() -> void:
	var home := _region.town_of("pauline").building("taktuk")
	for i in 4:
		var dog := AnimalModel.new()
		dog.kind = "dog"
		dog.tint = DogSled.COATS[(i * 2 + 1) % 6]
		add_child(dog)
		var at := home.to_global(Vector3(-3.4 - 1.5 * (i % 2), 0, 5.4 + 1.3 * i))
		at.y = _region.terrain.top_at(at.x, at.z) - 0.05
		dog.global_position = at
		dog.rotation.y = i * 1.7
		dog.lying = 1.0 if i != 2 else 0.0
		_dogs.append(dog)


func _build_gates() -> void:
	var steps: Array = QuestLog.data()[RACE]["steps"]
	for step: Dictionary in steps:
		if not step.has("radius"):
			continue
		var gate := Node3D.new()
		add_child(gate)
		gate.position = Vector3(step["x"], _region.data.height_at(step["x"], step["z"]), step["z"])
		gate.rotation.y = deg_to_rad(step.get("turn", 0.0))
		for side: float in [-1.0, 1.0]:
			Furniture.box(gate, Vector3(side * 4.5, 1.5, 0), Vector3(0.09, 3.2, 0.09), "Wood")
			Furniture.box(gate, Vector3(side * 4.5 - side * 0.55, 2.7, 0), Vector3(1.0, 0.7, 0.03), "Cloth#b5342a")
			Props.block(gate, Vector3(side * 4.5, 1.5, 0), Vector3(0.15, 3.0, 0.15))
		_gates.append(gate)
