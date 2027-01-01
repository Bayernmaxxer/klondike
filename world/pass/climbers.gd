class_name Climbers
extends Node3D
## Die Menschenkette auf der Goldenen Treppe: viele leichte Figuren, die abwechselnd zwei Schritte zeigen.

const FROM_Z := 18.0
const TO_Z := -395.0
const X := -5.0
const GAP := 3.0
const SPEED := 0.42
const STEP_SECONDS := 0.85

var count := 0

var _region: CreekRegion
var _steps: Array[MultiMesh] = []
var _way := PackedVector3Array()
var _lengths := PackedFloat32Array()
var _total := 0.0
var _moved := 0.0
var _time := 0.0


func setup(region: CreekRegion) -> void:
	_region = region
	var z := FROM_Z
	while z >= TO_Z:
		var side := X + sin(z * 0.05) * 0.5
		_way.append(Vector3(side, region.data.height_at(side, z) + region.terrain.snow_depth_at(side, z) * 0.5, z))
		_lengths.append(_total)
		if _way.size() > 1:
			_total += _way[-1].distance_to(_way[-2])
			_lengths[-1] = _total
		z -= 1.0
	count = int(_total / GAP)
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/pass/climber.gdshader")
	for name: String in ["climber_a", "climber_b"]:
		var mesh := Props.meshes(load("res://assets/props/%s.glb" % name).instantiate())[0].mesh
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		# Ohne eigene Farbe je Figur mischt der Browser-Renderer die Punktfarben falsch.
		many.use_colors = true
		many.mesh = mesh
		many.instance_count = count
		for i in count:
			many.set_instance_color(i, Color.WHITE)
			many.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), 0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = material
		node.custom_aabb = AABB(Vector3(X - 4, 100, TO_Z - 4), Vector3(8, 200, FROM_Z - TO_Z + 8))
		add_child(node)
		_steps.append(many)
	_show()


## Nachts und im Sturm steht die Kette still, dann ist niemand am Hang.
func set_open(value: bool) -> void:
	visible = value


func place_at(along: float) -> Vector3:
	var low := clampi(_lengths.bsearch(along), 1, _way.size() - 1)
	return _way[low - 1].lerp(_way[low], inverse_lerp(_lengths[low - 1], _lengths[low], along))


func _process(delta: float) -> void:
	if not visible or _region == null or _region.player.global_position.z > 380.0:
		return
	_time += delta
	_moved = fposmod(_moved + SPEED * delta, GAP)
	_show()


func _show() -> void:
	var nothing := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -500, 0))
	# Auf der niedrigen Stufe gehen halb so viele.
	var every := 2 if Settings.quality == 0 else 1
	for i in count:
		var along := i * GAP + _moved
		if along >= _total or i % every > 0:
			for many in _steps:
				many.set_instance_transform(i, nothing)
			continue
		var at := place_at(along)
		var ahead := place_at(minf(along + 1.0, _total - 0.01))
		var beat := _time / STEP_SECONDS + fposmod(i * 0.37, 1.0)
		var left := int(beat) % 2
		var size := (0.93 + 0.12 * fposmod(i * 0.71, 1.0)) * smoothstep(0.0, 2.5, minf(along, _total - along))
		var turn := atan2(ahead.x - at.x, ahead.z - at.z) + sin(i * 3.1) * 0.12
		at.y += absf(sin(fposmod(beat, 1.0) * PI)) * 0.05
		_steps[left].set_instance_transform(i, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * maxf(size, 0.001)), at))
		_steps[1 - left].set_instance_transform(i, nothing)
