class_name Vegetation
extends Node3D
## Wald, Felsen und Gras mit wenigen Zeichenaufrufen.
## Nahe Bäume sind echte Modelle, ferne nur Bilder. Gras wandert mit der Kamera mit.

const TREE_FILES: Array[String] = ["spruce_a", "spruce_b", "spruce_c"]
const TREE_HEIGHTS: Array[float] = [13.0, 9.0, 4.2]
const NEAR_LIMIT := 260
const BUCKET := 32.0

var _shape: CreekShape
var _field: HeightField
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
var _near_material := ShaderMaterial.new()
var _rock_materials: Array[ShaderMaterial] = []
var _bodies: Array[RID] = []
var _shapes: Array[RID] = []


func build(shape: CreekShape, field: HeightField) -> void:
	_shape = shape
	_field = field
	_build_trees()
	_build_rocks()
	_build_grass()


func apply_quality(profile: Dictionary) -> void:
	_tree_distance = profile["tree_distance"]
	_grass_distance = profile["grass_distance"]
	_far_material.set_shader_parameter("near_radius", _tree_distance)
	_grass_material.set_shader_parameter("radius", _grass_distance)
	for rocks in _rocks:
		rocks.visible_instance_count = int(rocks.instance_count * profile["rocks"])
	_scatter_grass(profile["grass"])
	_last_focus = Vector3.INF


func set_winter(value: bool) -> void:
	var amount := 1.0 if value else 0.0
	for material: ShaderMaterial in [_near_material, _far_material] + _rock_materials:
		material.set_shader_parameter("snow", amount)
	_grass_material.set_shader_parameter("winter", amount)


func update_focus(focus: Vector3) -> void:
	_grass_material.set_shader_parameter("focus", focus)
	_update_grass(focus, 160)
	if _last_focus.distance_to(focus) > 3.0:
		_last_focus = focus
		_update_near_trees(focus)


func _exit_tree() -> void:
	for rid in _bodies + _shapes:
		PhysicsServer3D.free_rid(rid)
	_bodies.clear()
	_shapes.clear()


func _build_trees() -> void:
	var trees := Scatter.trees(_shape, _field.half - 2.0, 5200, 11)
	var inner_count := trees.size()
	trees.append_array(Scatter.trees(_shape, 640.0, 9000, 12, _field.half))
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.center_offset = Vector3(0, 0.5, 0)
	var far := MultiMesh.new()
	far.transform_format = MultiMesh.TRANSFORM_3D
	far.use_custom_data = true
	far.mesh = quad
	far.instance_count = trees.size()
	var trunk := PhysicsServer3D.cylinder_shape_create()
	PhysicsServer3D.shape_set_data(trunk, {"radius": 0.24, "height": 4.0})
	_shapes.append(trunk)
	var body := _static_body()
	for i in trees.size():
		var tree := trees[i]
		var species := (i * 7 + int(absf(tree.origin.x))) % 3
		# Am Waldrand stehen eher kleine Bäume.
		if species == 0 and _shape.forest(tree.origin.x, tree.origin.z) < 0.35:
			species = 2
		far.set_instance_transform(i, tree)
		far.set_instance_custom_data(i, Color(species, TREE_HEIGHTS[species], 0, 0))
		if i < inner_count:
			var key := Vector2i((Vector2(tree.origin.x, tree.origin.z) / BUCKET).floor())
			if not _buckets.has(key):
				_buckets[key] = []
			_buckets[key].append([species, tree])
			if species != 2:
				PhysicsServer3D.body_add_shape(body, trunk, Transform3D(Basis(), tree.origin + Vector3.UP * 2.0))
	_far_material.shader = preload("res://world/vegetation/far_tree.gdshader")
	_far_material.set_shader_parameter("albedo", preload("res://assets/nature/spruce_far.png"))
	var far_node := _instance(far, _far_material, false)
	far_node.custom_aabb = AABB(Vector3(-700, -60, -700), Vector3(1400, 400, 1400))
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
		var node := _instance(near, _near_material, true)
		node.custom_aabb = far_node.custom_aabb


func _update_near_trees(focus: Vector3) -> void:
	var counts: Array[int] = [0, 0, 0]
	var reach := ceili(_tree_distance / BUCKET)
	var center := Vector2i((Vector2(focus.x, focus.z) / BUCKET).floor())
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			for entry: Array in _buckets.get(center + Vector2i(dx, dz), []):
				var species: int = entry[0]
				var tree: Transform3D = entry[1]
				if counts[species] < NEAR_LIMIT and tree.origin.distance_to(focus) < _tree_distance:
					_near[species].set_instance_transform(counts[species], tree)
					counts[species] += 1
	for species in 3:
		_near[species].visible_instance_count = counts[species]
	_far_material.set_shader_parameter("focus", focus)


func _build_rocks() -> void:
	var files: Array[String] = ["rock_07", "rock_09"]
	var body := _static_body()
	for i in files.size():
		var rocks := Scatter.rocks(_shape, _field.half - 6.0, 70, 21 + i)
		# Große zuerst: Auf der niedrigen Stufe fallen nur kleine weg.
		rocks.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.basis.x.length() > b.basis.x.length())
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = _first_mesh(load("res://assets/nature/%s.glb" % files[i]))
		multi.instance_count = rocks.size()
		var bounds := multi.mesh.get_aabb()
		for k in rocks.size():
			var rock := rocks[k]
			multi.set_instance_transform(k, rock)
			var size := rock.basis.x.length()
			if size > 0.7:
				var ball := PhysicsServer3D.sphere_shape_create()
				PhysicsServer3D.shape_set_data(ball, size * bounds.size.y * 0.5)
				_shapes.append(ball)
				PhysicsServer3D.body_add_shape(body, ball, Transform3D(Basis(), rock * bounds.get_center()))
		var material := ShaderMaterial.new()
		material.shader = preload("res://world/vegetation/rock.gdshader")
		material.set_shader_parameter("albedo", load("res://assets/nature/%s.jpg" % files[i]))
		_rock_materials.append(material)
		_rocks.append(multi)
		_instance(multi, material, true)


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
	node.custom_aabb = AABB(Vector3(-300, -60, -300), Vector3(600, 300, 600))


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
		var normal := _field.normal_at(x, z)
		var ground := _shape.surface(x, z, normal)
		var size := (1.0 - ground.r) * (1.0 - ground.g) * (1.0 - 0.6 * ground.b)
		size = 0.0 if size < 0.35 else size * (0.6 + 0.8 * _grass_cells[i].x)
		var basis := Basis(Vector3.UP, _grass_cells[i].y * 40.0).scaled(Vector3(1, 0.8 + 0.5 * _grass_cells[i].x, 1) * maxf(size, 0.0001))
		_grass.set_instance_transform(i, Transform3D(basis, Vector3(x, _field.height_at(x, z) - 0.03, z)))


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
