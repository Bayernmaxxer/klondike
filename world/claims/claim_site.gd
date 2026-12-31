class_name ClaimSite
extends Node3D
## Ein Claim in der Landschaft: Pfosten, Schacht mit Haspel, Halde, Rinne und Arbeiter.

const SHAFT := Vector3(0, 0, 0)
const POST := Vector3(3.6, 0, 2.6)
const DUMP := Vector3(-3.6, 0, 0.6)
const SLUICE := Vector3(-3.4, 0, 4.6)
const LOOKS: Array[Dictionary] = [
	{"kind": "man_heavy", "look": {"hair": "3a2a1c", "beard": 0.9, "head": "hat", "hat": "4a3c30", "shirt": "8a5a4a", "vest": "4a4a44"}},
	{"kind": "player", "look": {"hair": "8a6a3a", "beard": 0.4, "head": "cap", "hat": "5a5048", "shirt": "7a8a94", "vest": "5a4636"}},
	{"kind": "man_dark", "look": {"hair": "14100e", "beard": 0.5, "head": "hat", "hat": "5c4a38", "shirt": "a89a7c", "vest": "3e4650"}}]
const PLACES: Array[Vector3] = [Vector3(-1.5, 0, 0.7), Vector3(-2.2, 0, 2.6), Vector3(1.3, 0, 1.2)]

var claim: Claim
var label := Label3D.new()

var _region: CreekRegion
var _shaft := Node3D.new()
var _dump := MeshInstance3D.new()
var _sluice: Node3D
var _smoke: CPUParticles3D
var _glow := OmniLight3D.new()
var _people: Array[PlayerModel] = []
var _time := randf() * 9.0


func setup(region: CreekRegion, new_claim: Claim, place: Vector3, turn: float) -> void:
	_region = region
	claim = new_claim
	position = place
	rotation.y = turn
	var post := Props.spawn("claim_post", self, _on_ground(POST, 0.0))
	label.font_size = 40
	label.pixel_size = 0.0016
	label.modulate = Color(0.93, 0.88, 0.74)
	label.outline_size = 0
	label.shaded = true
	label.position = Vector3(0, 1.22, 0.05)
	label.visibility_range_end = 40.0
	post.add_child(label)
	add_child(_shaft)
	_shaft.position = _on_ground(SHAFT, 0.35)
	Props.spawn("windlass", _shaft)
	Props.block(_shaft, Vector3(0, 0.3, 0), Vector3(1.7, 0.6, 1.7))
	_smoke = Smoke.add(_shaft, Vector3(0, 0.6, 0), 0.5)
	_glow.light_color = Color(1.0, 0.5, 0.2)
	_glow.omni_range = 5.0
	_glow.position = Vector3(0, 0.9, 0)
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 60.0
	_shaft.add_child(_glow)
	var cone := SphereMesh.new()
	cone.radius = 1.0
	cone.height = 1.3
	cone.is_hemisphere = true
	cone.radial_segments = 18
	cone.rings = 6
	_dump.mesh = cone
	var gravel := Props.material("Gravel").duplicate() as StandardMaterial3D
	if gravel:
		gravel.uv1_scale = Vector3(7, 3, 1)
		gravel.albedo_color = Color(0.55, 0.46, 0.38)
		_dump.material_override = gravel
	add_child(_dump)
	refresh()


func shaft_place() -> Vector3:
	return _shaft.global_position


func post_place() -> Vector3:
	return to_global(_on_ground(POST, 0.0))


func dump_place() -> Vector3:
	return to_global(_on_ground(SLUICE if claim.has_sluice else DUMP, 0.0))


func refresh() -> void:
	var words := {"none": "FREI", "staked": "ABGESTECKT", "owned": "IN BESITZ"}
	label.text = "CLAIM\n%s\n%s" % [claim.name.to_upper(), words[claim.status]]
	var busy := claim.is_owned() or claim.depth > 0
	_shaft.visible = busy
	_shaft.process_mode = Node.PROCESS_MODE_INHERIT if busy else Node.PROCESS_MODE_DISABLED
	var size := pow(claim.loads, 0.4) * 0.42
	_dump.visible = claim.loads > 0
	_dump.position = _on_ground(DUMP, 0.2)
	_dump.scale = Vector3(size, size * 0.75, size)
	if claim.has_sluice and _sluice == null:
		_sluice = Node3D.new()
		add_child(_sluice)
		_sluice.position = _on_ground(SLUICE, 0.2)
		_sluice.rotation.y = PI / 2.0
		Props.spawn("sluice", _sluice)
		Props.block(_sluice, Vector3(0, 0.4, 0), Vector3(0.6, 1.0, 3.6))
	while _people.size() > claim.workers:
		_people.pop_back().queue_free()
	while _people.size() < claim.workers:
		var i := _people.size()
		var person := PlayerModel.new()
		person.kind = LOOKS[i]["kind"]
		person.look = LOOKS[i]["look"]
		add_child(person)
		for part: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
			part.visibility_range_end = 80.0
		person.position = _on_ground(PLACES[i], 0.55)
		var goal := SHAFT if i != 1 else DUMP
		person.rotation.y = atan2(goal.x - PLACES[i].x, goal.z - PLACES[i].z)
		person.set_pose("dig")
		Props.spawn("shovel", person, Vector3.ZERO).name = "Tool"
		_people.append(person)


func _process(delta: float) -> void:
	if claim == null:
		return
	var distance := _region.player.global_position.distance_to(global_position)
	visible = distance < 300.0 and not _region.underground
	if not visible:
		return
	_time += delta
	_smoke.emitting = claim.fire > 0.0
	_glow.visible = claim.fire > 0.0
	_glow.light_energy = 1.4 + sin(_time * 9.0) * 0.2 + sin(_time * 5.3) * 0.2
	var hour := fposmod(_region.town.hours(), 24.0)
	var working := hour >= Claim.WORK_START and hour < Claim.WORK_END and claim.stock > 0.0
	for i in _people.size():
		var person := _people[i]
		person.visible = working and distance < 85.0
		if not person.visible:
			continue
		var beat := sin(_time * (2.2 + i * 0.25) + i * 2.0)
		person.hand_sway = Vector2(0, -beat * 0.4)
		person.advance(0.0, delta)
		var tool := person.get_node("Tool") as Node3D
		tool.global_position = person.hands() - person.global_basis * Basis(Vector3.RIGHT, -0.95 - beat * 0.5) * Vector3(0, 0.75, 0)
		tool.global_basis = person.global_basis.orthonormalized() * Basis(Vector3.RIGHT, -0.95 - beat * 0.5)


## Punkt auf dem Boden in eigenen Koordinaten. `sink` = Anteil der Schneetiefe, auf dem das Ding steht.
func _on_ground(at: Vector3, sink: float) -> Vector3:
	var spot := to_global(at)
	var height := _region.data.height_at(spot.x, spot.z) + _region.terrain.snow_depth_at(spot.x, spot.z) * sink
	return Vector3(at.x, height - global_position.y, at.z)
