class_name Stairs
extends Node3D
## Die Goldene Treppe: zwei Reihen ausgetretener Stufen im Schnee, daneben ein Halteseil, und die Lastenseilbahn.

const BOTTOM := -70.0
const TOP := -230.0
const TREAD := 0.44
const CARGO := 7

var _region: CreekRegion
var _cable := PackedVector3Array()
var _cargo: Array[Node3D] = []
var _moved := 0.0


func setup(region: CreekRegion) -> void:
	_region = region
	for x: float in [0.0, Climbers.X]:
		_add_steps(x)
	_add_rope(-2.5)
	_add_tramway(-24.0)


func _add_steps(x: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := BOTTOM
	var count := 0
	while z > TOP:
		var back := z - TREAD
		var side := x + (sin(z * 0.05) * 0.5 if x != 0.0 else 0.0)
		var low := _region.data.height_at(side, z) + 0.05
		var high := _region.data.height_at(side, back) + 0.05
		var half := 0.62 + 0.07 * sin(count * 2.3)
		var wear := 0.03 * sin(count * 1.7)
		# Trittfläche, Stirn und abgerundete Ränder in den Schnee
		_quad(tool, Vector3(side - half, high + wear, z), Vector3(side + half, high, z), Vector3(side + half, high, back), Vector3(side - half, high + wear, back))
		_quad(tool, Vector3(side - half, low - 0.1, z + 0.05), Vector3(side + half, low - 0.1, z + 0.05), Vector3(side + half, high, z), Vector3(side - half, high + wear, z))
		for way: float in [-1.0, 1.0]:
			# Der Rand fällt als glatte Böschung in den Hang ab.
			var outer := side + (half + 0.55) * way
			var a := Vector3(side + half * way, high + 0.06, z)
			var b := Vector3(outer, _region.data.height_at(outer, z) - 0.05, z)
			var c := Vector3(outer, _region.data.height_at(outer, back) - 0.05, back)
			var d := Vector3(side + half * way, high + 0.06 + (high - low), back)
			if way > 0.0:
				_quad(tool, a, b, c, d)
			else:
				_quad(tool, b, a, d, c)
		z = back
		count += 1
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color(0.64, 0.68, 0.75)
	snow.roughness = 0.9
	snow.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = snow
	node.visibility_range_end = 500.0
	add_child(node)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a, c, b, a, d, c]:
		tool.set_smooth_group(-1)
		tool.add_vertex(point)


func _add_rope(x: float) -> void:
	var tops := PackedVector3Array()
	var z := BOTTOM + 2.0
	while z > TOP - 4.0:
		var foot := Vector3(x, _region.data.height_at(x, z), z)
		_beam(foot + Vector3.DOWN * 0.3, foot + Vector3.UP * 1.25, 0.09, "Wood")
		tops.append(foot + Vector3.UP * 1.1)
		z -= 9.0
	for i in tops.size() - 1:
		var middle := (tops[i] + tops[i + 1]) * 0.5 + Vector3.DOWN * 0.22
		_beam(tops[i], middle, 0.04, "Rope")
		_beam(middle, tops[i + 1], 0.04, "Rope")


## Holzböcke tragen ein Seil, an dem Kisten zum Gipfel schweben.
func _add_tramway(x: float) -> void:
	for z: float in [14.0, -32.0, -78.0, -128.0, -178.0, -226.0, -252.0]:
		var foot := Vector3(x, _region.data.height_at(x, z), z)
		var head := foot + Vector3.UP * 6.2
		for way: float in [-1.0, 1.0]:
			_beam(foot + Vector3(way * 1.6, -0.5, 0), head + Vector3(way * 0.25, 0, 0), 0.2, "Wood")
			_beam(foot + Vector3(way * 1.0, 2.2, 0), foot + Vector3(-way * 1.0, 2.2, 0), 0.13, "Wood")
			Props.block(self, foot + Vector3(way * 1.45, 1.0, 0), Vector3(0.35, 2.4, 0.35))
		_beam(head + Vector3(-1.0, 0, 0), head + Vector3(1.0, 0, 0), 0.18, "Wood")
		_cable.append(head + Vector3(0.75, -0.05, 0))
	for i in _cable.size() - 1:
		for side: float in [0.0, -1.5]:
			var shift := Vector3(side, 0, 0)
			var middle := (_cable[i] + _cable[i + 1]) * 0.5 + Vector3.DOWN * 0.6
			_beam(_cable[i] + shift, middle + shift, 0.035, "Metal")
			_beam(middle + shift, _cable[i + 1] + shift, 0.035, "Metal")
	for i in CARGO:
		var load_node := Node3D.new()
		add_child(load_node)
		Props.spawn(["crate_a", "crate_b", "sack"][i % 3], load_node, Vector3(0, -1.55, 0))
		for part in Props.meshes(load_node):
			part.visibility_range_end = 320.0
		var line := MeshInstance3D.new()
		var stick := CylinderMesh.new()
		stick.top_radius = 0.02
		stick.bottom_radius = 0.02
		stick.height = 1.0
		stick.radial_segments = 4
		line.mesh = stick
		line.material_override = Props.material("Metal")
		line.position.y = -0.5
		load_node.add_child(line)
		_cargo.append(load_node)


func _process(delta: float) -> void:
	if _region == null or _region.player.global_position.distance_to(Vector3(0, 200, -100)) > 480.0:
		return
	_moved = fposmod(_moved + delta * 0.012, 1.0)
	for i in _cargo.size():
		var along := fposmod(_moved + float(i) / _cargo.size(), 1.0) * (_cable.size() - 1)
		var piece := mini(int(along), _cable.size() - 2)
		var share := along - piece
		_cargo[i].position = _cable[piece].lerp(_cable[piece + 1], share) + Vector3.DOWN * (1.2 * minf(share, 1.0 - share))
		_cargo[i].rotation.z = sin(Time.get_ticks_msec() * 0.0009 + i * 2.0) * 0.06


func _beam(from: Vector3, to: Vector3, thick: float, kind: String) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(thick, from.distance_to(to), thick)
	node.mesh = box
	node.material_override = Props.material(kind)
	node.visibility_range_end = 420.0 if thick > 0.05 else 200.0
	var up := (to - from).normalized()
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	node.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)
	add_child(node)
