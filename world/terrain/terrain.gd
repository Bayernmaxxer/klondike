class_name Terrain
extends Node3D
## Leichtes Gelände: Kacheln in drei Feinheiten plus Bergkulisse.

const CELL_SIZE := 2.0
const CELLS := 256
const CHUNK_CELLS := 32
const LOD_RANGES: Array[float] = [0.0, 105.0, 200.0, 0.0]

var field := HeightField.new(CELLS, CELL_SIZE)
var material := ShaderMaterial.new()
## r = Höhe, g = Schneetiefe, für alle Schnee-Shader.
var surface_texture: ImageTexture
var winter := false

var _snow: HeightField


## Baut alles häppchenweise auf und meldet den Fortschritt von 0 bis 1.
func build(shape: CreekShape, progress: Callable) -> void:
	_setup_material()
	var budget := FrameBudget.new(get_tree())
	for row in field.side:
		field.fill_row(row, shape.height)
		if budget.spent():
			progress.call(0.3 * row / field.side)
			await budget.next_frame()
	_snow = HeightField.new(CELLS, CELL_SIZE)
	for row in field.side:
		_snow.fill_row(row, func(x: float, z: float) -> float: return shape.snow_depth(x, z, field.normal_at(x, z)))
		if budget.spent():
			progress.call(0.3 + 0.1 * row / field.side)
			await budget.next_frame()
	var values := PackedFloat32Array()
	values.resize(field.heights.size() * 2)
	for i in field.heights.size():
		values[i * 2] = field.heights[i]
		values[i * 2 + 1] = _snow.heights[i]
	surface_texture = ImageTexture.create_from_image(
		Image.create_from_data(field.side, field.side, false, Image.FORMAT_RGF, values.to_byte_array()))
	material.set_shader_parameter("surface_data", surface_texture)
	var chunks := CELLS / CHUNK_CELLS
	for i in chunks * chunks:
		var chunk := Vector2i(i % chunks, i / chunks)
		for lod in 3:
			var instance := MeshInstance3D.new()
			instance.mesh = TerrainMesher.build_chunk(field, chunk, CHUNK_CELLS, 1 << lod, shape.surface)
			instance.material_override = material
			instance.visibility_range_begin = LOD_RANGES[lod]
			instance.visibility_range_end = LOD_RANGES[lod + 1]
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(instance)
			if budget.spent():
				progress.call(0.4 + 0.5 * i / (chunks * chunks))
				await budget.next_frame()
	var backdrop := MeshInstance3D.new()
	backdrop.mesh = TerrainMesher.build_backdrop(shape, field.half, 64)
	backdrop.material_override = material
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(backdrop)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = field.to_collision_shape()
	collision.scale = Vector3.ONE * CELL_SIZE
	body.add_child(collision)
	add_child(body)
	progress.call(0.95)
	await budget.next_frame()


func snow_depth_at(x: float, z: float) -> float:
	return _snow.height_at(x, z) if winter else 0.0


func set_winter(value: bool) -> void:
	winter = value
	material.set_shader_parameter("winter", 1.0 if value else 0.0)


func apply_quality(profile: Dictionary) -> void:
	material.set_shader_parameter("use_normal_maps", profile["normal_maps"])


func _setup_material() -> void:
	material.shader = preload("res://world/terrain/ground.gdshader")
	var textures := {
		"grass": preload("res://assets/nature/ground_grass.jpg"), "gravel": preload("res://assets/nature/ground_gravel.jpg"),
		"rock": preload("res://assets/nature/ground_rock.jpg"), "earth": preload("res://assets/nature/ground_earth.jpg"),
		"grass_n": preload("res://assets/nature/ground_grass_n.png"), "gravel_n": preload("res://assets/nature/ground_gravel_n.png"),
		"snow_n": preload("res://assets/nature/snow_n.png"),
		"rock_n": preload("res://assets/nature/ground_rock_n.png"), "earth_n": preload("res://assets/nature/ground_earth_n.png"),
	}
	for key: String in textures:
		material.set_shader_parameter(key, textures[key])
