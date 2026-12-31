class_name PanView
extends Node3D
## Goldpfanne in den Händen der Figur, mit schwappendem Inhalt und sichtbaren Goldkörnern.

const MAX_GRAINS := 60

var _dish := Node3D.new()
var _contents := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _grains := MultiMeshInstance3D.new()
var _spots: Array[Vector3] = []
var _swirl := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dish)
	Props.spawn("pan", _dish)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.172
	disc.bottom_radius = 0.172
	disc.height = 0.0005
	disc.radial_segments = 32
	disc.rings = 0
	_contents.mesh = disc
	_contents.position.y = 0.038
	_material.shader = preload("res://world/gold/pan_contents.gdshader")
	_material.set_shader_parameter("gravel", preload("res://assets/props/gravel.jpg"))
	_material.set_shader_parameter("waves", preload("res://assets/nature/ground_gravel_n.png"))
	_contents.material_override = _material
	_dish.add_child(_contents)
	var grain := SphereMesh.new()
	grain.radius = 0.5
	grain.height = 0.55
	grain.radial_segments = 6
	grain.rings = 3
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.72, 0.22)
	gold.metallic = 0.75
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = Color(0.55, 0.32, 0.05)
	gold.emission_energy_multiplier = 0.5
	grain.material = gold
	_grains.multimesh = MultiMesh.new()
	_grains.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_grains.multimesh.mesh = grain
	_grains.multimesh.instance_count = MAX_GRAINS
	_grains.multimesh.visible_instance_count = 0
	_dish.add_child(_grains)


## Legt zu Beginn fest, wie viele Körner die Pfanne enthält.
func fill(run: PanRun) -> void:
	_spots.clear()
	var count := clampi(ceili(run.grams * 14.0), 1, MAX_GRAINS - 1)
	for i in count:
		var angle := randf() * TAU
		_spots.append(Vector3(cos(angle), sin(angle), randf_range(0.0016, 0.0034)) * Vector3(sqrt(randf()), sqrt(randf()), 1.0))
	if run.nugget > 0.0:
		_spots.append(Vector3(0.1, 0.1, 0.006 + 0.0011 * run.nugget))


## `tilt` ist die Mausposition im Kreis, Länge höchstens 1.
func show_run(run: PanRun, tilt: Vector2, delta: float) -> void:
	_swirl += run.speed * TAU * delta * 0.8
	_dish.rotation = Vector3(tilt.y * 0.16, 0, -tilt.x * 0.16)
	_material.set_shader_parameter("sand", run.sand)
	_material.set_shader_parameter("swirl", _swirl)
	_material.set_shader_parameter("tilt", tilt)
	_material.set_shader_parameter("churn", clampf(run.speed / 2.0, 0.0, 1.0))
	# Gold ist schwer: Es bleibt am tiefsten Punkt liegen und taucht erst am Ende auf.
	var visible_share := smoothstep(0.42, 0.04, run.sand)
	var shown := 0
	for i in _spots.size():
		var is_nugget := run.nugget > 0.0 and i == _spots.size() - 1
		if not is_nugget and float(i) / _spots.size() > run.kept:
			continue
		var spread := lerpf(0.115, 0.05, 1.0 - run.sand)
		var spot := Vector2(_spots[i].x, _spots[i].y) * spread + tilt * lerpf(0.02, 0.075, 1.0 - run.sand)
		spot = spot.rotated(sin(_swirl * 0.5 + i) * 0.12).limit_length(0.125)
		var size: float = _spots[i].z * (visible_share if not is_nugget else smoothstep(0.75, 0.4, run.sand))
		if size < 0.0004:
			continue
		var turned := Basis(Vector3.UP, i * 1.7).scaled(Vector3(size * 1.4, size * 0.7, size))
		_grains.multimesh.set_instance_transform(shown, Transform3D(turned, Vector3(spot.x, 0.0392, spot.y)))
		shown += 1
	_grains.multimesh.visible_instance_count = shown
