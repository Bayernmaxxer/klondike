class_name Vegetation
extends Node3D
## Wald, Felsen und Gras mit wenigen Zeichenaufrufen.
## Nahe Bäume sind echte Modelle, ferne nur Bilder. Gras wandert mit der Kamera mit.

const TREE_FILES: Array[String] = ["spruce_a", "spruce_b", "spruce_c"]
const TREE_HEIGHTS: Array[float] = [13.0, 9.0, 4.2]
## Hoher Norden: Der Waldkanal trägt Meereis, dort wächst nichts.
var is_sea_ice := false:
	set(value):
		is_sea_ice = value
		_grass_material.set_shader_parameter("tundra", 1.0 if value else 0.0)

const NEAR_LIMIT := 420
const BUCKET := 32.0
const FIELD := 256.0
## So nah sind Baumstämme fest.
const SOLID_DISTANCE := 14.0

var _data: RegionData
var _quad := QuadMesh.new()
var _far_nodes: Array[MultiMeshInstance3D] = []
var _near_nodes: Array[MultiMeshInstance3D] = []
var _rock_nodes: Array[MultiMeshInstance3D] = []
var _trunk: RID
var _trunk_body: RID
var _near: Array[MultiMesh] = []
var _far_material := ShaderMaterial.new()
var _buckets := {}
var _rocks: Array[MultiMesh] = []
var _grass := MultiMesh.new()
var _grass_material := ShaderMaterial.new()
var _grass_cells := PackedVector2Array()
var _tree_distance := 60.0
var _grass_distance := 30.0
var _last_focus := Vector3.INF
var _grass_cursor := 0
var _winter := 0.0
var _near_material := ShaderMaterial.new()
var _rock_materials: Array[ShaderMaterial] = []
var _bodies: Array[RID] = []
var _shapes: Array[RID] = []


func build(data: RegionData, budget: FrameBudget) -> void:
	_data = data
	await _build_trees(budget)
	_build_rocks()
	_build_grass()


func apply_quality(profile: Dictionary) -> void:
	_tree_distance = profile["tree_distance"]
	_grass_distance = profile["grass_distance"]
	_far_material.set_shader_parameter("near_radius", _tree_distance)
	_grass_material.set_shader_parameter("radius", _grass_distance)
	for rocks in _rocks:
		# Große stehen vorn: Auf der niedrigen Stufe fallen nur kleine weg.
		rocks.visible_instance_count = ceili(rocks.instance_count * profile["rocks"])
	for node in _far_nodes:
		node.visibility_range_end = profile["tree_view"]
	for node in _rock_nodes:
		node.visibility_range_end = 150.0 + 2.0 * _tree_distance
	_scatter_grass(profile["grass"])
	_last_focus = Vector3.INF


func set_winter(value: bool) -> void:
	var amount := 1.0 if value else 0.0
	for material: ShaderMaterial in [_near_material, _far_material] + _rock_materials:
		material.set_shader_parameter("snow", amount)
	_winter = amount
	_grass_material.set_shader_parameter("winter", amount)


func update_focus(focus: Vector3) -> void:
	_grass_material.set_shader_parameter("focus", focus)
	_update_grass(focus, 160)
	if _last_focus.distance_to(focus) > 3.0:
		_last_focus = focus
		_update_near_trees(focus)


## Nächster Baum in Reichweite als Ort, sonst Vector3.INF.
func nearest_tree(focus: Vector3, reach: float) -> Vector3:
	var best := Vector3.INF
	var nearest := reach
	for dz: float in [-reach, reach]:
		for dx: float in [-reach, reach]:
			var span: Vector2i = _buckets.get(Vector2i(floori((focus.x + dx) / BUCKET), floori((focus.z + dz) / BUCKET)), Vector2i.ZERO)
			for i in range(span.x, span.y):
				var origin := Vector3(_data.trees[i * 6], _data.trees[i * 6 + 1], _data.trees[i * 6 + 2])
				var distance := origin.distance_to(focus)
				if distance < nearest:
					nearest = distance
					best = origin
	return best


func _exit_tree() -> void:
	for rid in _bodies + _shapes:
		PhysicsServer3D.free_rid(rid)
	_bodies.clear()
	_shapes.clear()


func _build_trees(budget: FrameBudget) -> void:
	_far_material.shader = preload("res://world/vegetation/far_tree.gdshader")
	_far_material.set_shader_parameter("albedo", preload("res://assets/nature/spruce_far.png"))
	_near_material.shader = preload("res://world/vegetation/foliage.gdshader")
	_near_material.set_shader_parameter("albedo", preload("res://assets/nature/spruce.png"))
	_near_material.set_shader_parameter("sway", 0.006)
	for file in TREE_FILES:
		var near := MultiMesh.new()
		near.transform_format = MultiMesh.TRANSFORM_3D
		near.mesh = _first_mesh(load("res://assets/nature/%s.glb" % file))
		near.instance_count = NEAR_LIMIT
		near.visible_instance_count = 0
		_near.append(near)
		_near_nodes.append(_instance(near, _near_material, true))
	_quad.size = Vector2(1, 1)
	_quad.center_offset = Vector3(0, 0.5, 0)
	var trees := _data.trees
	var count := trees.size() / RegionData.STRIDE
	# Die Liste ist nach Feldern sortiert: Jeder Abschnitt wird ein eigenes, ausblendbares Stück.
	var start := 0
	var bucket_start := 0
	var field := Vector2i.MAX
	var bucket := Vector2i.MAX
	for i in count + 1:
		var next_field := Vector2i.MAX
		var next_bucket := Vector2i.MAX
		if i < count:
			var x := trees[i * 6]
			var z := trees[i * 6 + 2]
			next_field = Vector2i(floori(x / FIELD), floori(z / FIELD))
			next_bucket = Vector2i(floori(x / BUCKET), floori(z / BUCKET))
		if next_bucket != bucket or i == _data.inner_trees:
			if i > bucket_start and bucket_start < _data.inner_trees:
				_buckets[bucket] = Vector2i(bucket_start, i)
			bucket = next_bucket
			bucket_start = i
		if next_field != field or i == _data.inner_trees:
			if i > start:
				_add_far_trees(start, i)
			field = next_field
			start = i
			if budget.spent():
				await budget.next_frame()
	_trunk = PhysicsServer3D.cylinder_shape_create()
	PhysicsServer3D.shape_set_data(_trunk, {"radius": 0.24, "height": 4.0})
	_shapes.append(_trunk)
	_trunk_body = _static_body()


func _add_far_trees(from: int, to: int) -> void:
	var trees := _data.trees
	var buffer := PackedFloat32Array()
	buffer.resize((to - from) * 16)
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in range(from, to):
		var t := i * 6
		var o := (i - from) * 16
		var size := trees[t + 3]
		var point := Vector3(trees[t], trees[t + 1], trees[t + 2])
		buffer[o] = size
		buffer[o + 3] = point.x
		buffer[o + 5] = size
		buffer[o + 7] = point.y
		buffer[o + 10] = size
		buffer[o + 11] = point.z
		buffer[o + 12] = trees[t + 5]
		buffer[o + 13] = TREE_HEIGHTS[int(trees[t + 5])]
		low = low.min(point)
		high = high.max(point)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = _quad
	multi.instance_count = to - from
	multi.buffer = buffer
	var node := _instance(multi, _far_material, false)
	node.custom_aabb = AABB(low, high - low + Vector3.UP * 18.0).grow(6.0)
	_far_nodes.append(node)


func _update_near_trees(focus: Vector3) -> void:
	var counts: Array[int] = [0, 0, 0]
	var reach := ceili(_tree_distance / BUCKET)
	var center := Vector2i(floori(focus.x / BUCKET), floori(focus.z / BUCKET))
	var trees := _data.trees
	PhysicsServer3D.body_clear_shapes(_trunk_body)
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var span: Vector2i = _buckets.get(center + Vector2i(dx, dz), Vector2i.ZERO)
			for i in range(span.x, span.y):
				var t := i * 6
				var origin := Vector3(trees[t], trees[t + 1], trees[t + 2])
				var distance := origin.distance_to(focus)
				var species := int(trees[t + 5])
				if distance > _tree_distance or counts[species] >= NEAR_LIMIT:
					continue
				var basis := Basis(Vector3.UP, trees[t + 4]).scaled(Vector3.ONE * trees[t + 3])
				_near[species].set_instance_transform(counts[species], Transform3D(basis, origin))
				counts[species] += 1
				if distance < SOLID_DISTANCE and species != 2:
					PhysicsServer3D.body_add_shape(_trunk_body, _trunk, Transform3D(Basis(), origin + Vector3.UP * 2.0))
	for species in 3:
		_near[species].visible_instance_count = counts[species]
		_near_nodes[species].custom_aabb = AABB(focus - Vector3.ONE * _tree_distance, Vector3.ONE * _tree_distance * 2.0).grow(18.0)
	_far_material.set_shader_parameter("focus", focus)


func _build_rocks() -> void:
	var meshes: Array[Mesh] = []
	for file: String in ["rock_07", "rock_09"]:
		var material := ShaderMaterial.new()
		material.shader = preload("res://world/vegetation/rock.gdshader")
		material.set_shader_parameter("albedo", load("res://assets/nature/%s.jpg" % file))
		_rock_materials.append(material)
		meshes.append(_first_mesh(load("res://assets/nature/%s.glb" % file)))
	var rocks := _data.rocks
	var groups := {}
	for i in rocks.size() / 6:
		var origin := Vector3(rocks[i * 6], rocks[i * 6 + 1], rocks[i * 6 + 2])
		var size := rocks[i * 6 + 3]
		var kind := int(rocks[i * 6 + 5])
		var place := Transform3D(Basis(Vector3.UP, rocks[i * 6 + 4]).scaled(Vector3.ONE * size), origin)
		var key := Vector3i(floori(origin.x / 128.0), floori(origin.z / 128.0), kind)
		groups.get_or_add(key, []).append(place)
	for key: Vector3i in groups:
		var mesh := meshes[key.z]
		var bounds := mesh.get_aabb()
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = groups[key].size()
		var body := RID()
		for k in multi.instance_count:
			var rock: Transform3D = groups[key][k]
			multi.set_instance_transform(k, rock)
			var size := rock.basis.x.length()
			if size > 0.7:
				if not body.is_valid():
					body = _static_body()
				var ball := PhysicsServer3D.sphere_shape_create()
				PhysicsServer3D.shape_set_data(ball, size * bounds.size.y * 0.5)
				_shapes.append(ball)
				PhysicsServer3D.body_add_shape(body, ball, Transform3D(Basis(), rock * bounds.get_center()))
		_rocks.append(multi)
		_rock_nodes.append(_instance(multi, _rock_materials[key.z], true))


func _build_grass() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn: float in [0.0, 1.35]:
		var side := Vector3.RIGHT.rotated(Vector3.UP, turn) * 0.55
		var corners: Array[Vector3] = [-side, side, side + Vector3.UP * 0.5, -side + Vector3.UP * 0.5]
		var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			tool.set_normal(Vector3.UP)
			tool.set_uv(uvs[k])
			tool.add_vertex(corners[k])
	_grass.transform_format = MultiMesh.TRANSFORM_3D
	_grass.mesh = tool.commit()
	_grass_material.shader = preload("res://world/vegetation/grass.gdshader")
	_grass_material.set_shader_parameter("albedo", preload("res://assets/nature/grass.png"))
	var node := _instance(_grass, _grass_material, false)
	node.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 500, 2200))


func _scatter_grass(count: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	_grass_cells.resize(count)
	for i in count:
		_grass_cells[i] = Vector2(random.randf(), random.randf())
	_grass.instance_count = count
	_grass_cursor = 0
	if _last_focus.is_finite():
		_update_grass(_last_focus, count)


## Jedes Büschel hat einen festen Platz in einem Feld, das sich um die Kamera wiederholt.
func _update_grass(focus: Vector3, amount: int) -> void:
	var span := _grass_distance * 2.0
	var count := _grass_cells.size()
	for n in mini(amount, count):
		var i := _grass_cursor
		_grass_cursor = (_grass_cursor + 1) % count
		var x := focus.x + fposmod(_grass_cells[i].x * span - focus.x + _grass_distance, span) - _grass_distance
		var z := focus.z + fposmod(_grass_cells[i].y * span - focus.z + _grass_distance, span) - _grass_distance
		var ground := _data.surface_at(x, z)
		var size := (1.0 - ground.r) * (1.0 - ground.g) * (1.0 - 0.6 * ground.b)
		if is_sea_ice and _data.forest_at(x, z) > 0.4:
			size = 0.0
		if _winter > 0.5:
			# Im Winter schauen nur an dünnen Stellen einzelne Halme heraus.
			size *= 1.0 - smoothstep(0.05, 0.16, _data.snow_depth_at(x, z))
		size = 0.0 if size < 0.35 else size * (0.6 + 0.8 * _grass_cells[i].x)
		var basis := Basis(Vector3.UP, _grass_cells[i].y * 40.0).scaled(Vector3(1, 0.8 + 0.5 * _grass_cells[i].x, 1) * maxf(size, 0.0001))
		_grass.set_instance_transform(i, Transform3D(basis, Vector3(x, _data.height_at(x, z) - 0.03, z)))


func _instance(multi: MultiMesh, material: Material, shadows: bool) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	add_child(node)
	return node


func _static_body() -> RID:
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(body, get_world_3d().space)
	_bodies.append(body)
	return body


static func _first_mesh(scene: PackedScene) -> Mesh:
	var root := scene.instantiate()
	var mesh: Mesh = root.find_children("*", "MeshInstance3D", true, false)[0].mesh
	root.free()
	return mesh
