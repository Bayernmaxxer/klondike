class_name Terrain
extends Node3D
## Gelände: Darstellung über die Clipmap, Kollision als kleiner Ausschnitt um die Figur.

const PATCH_CELLS := 48
const PATCH_SLACK := 40.0

var data: RegionData
var material := ShaderMaterial.new()
var clipmap := Clipmap.new()
var winter := false

var _shape := HeightMapShape3D.new()
var _collision := CollisionShape3D.new()
var _patch_center := Vector2.INF


func build(region_data: RegionData) -> void:
	data = region_data
	material.shader = preload("res://world/terrain/ground.gdshader")
	material.set_shader_parameter("colors", preload("res://assets/nature/ground_colors.jpg"))
	material.set_shader_parameter("normals", preload("res://assets/nature/ground_normals.png"))
	data.apply_to(material)
	clipmap.setup(material)
	add_child(clipmap)
	_shape.map_width = PATCH_CELLS * 2 + 1
	_shape.map_depth = PATCH_CELLS * 2 + 1
	_collision.shape = _shape
	_collision.scale = Vector3.ONE * RegionData.CELL
	var body := StaticBody3D.new()
	body.add_child(_collision)
	add_child(body)


## Fester Boden entsteht um `focus`, feines Gelände um `view` (bei Kamerafahrten eine andere Stelle).
func update_focus(focus: Vector3, view := Vector3.INF) -> void:
	clipmap.update_focus(view if view.is_finite() else focus)
	var here := Vector2(focus.x, focus.z)
	if _patch_center.is_finite() and maxf(absf(here.x - _patch_center.x), absf(here.y - _patch_center.y)) < PATCH_SLACK:
		return
	var cell := Vector2i(((here + Vector2.ONE * RegionData.HALF) / RegionData.CELL).round())
	_patch_center = Vector2(cell) * RegionData.CELL - Vector2.ONE * RegionData.HALF
	_shape.map_data = data.height.collision_patch(cell, PATCH_CELLS)
	_collision.position = Vector3(_patch_center.x, 0, _patch_center.y)


func snow_depth_at(x: float, z: float) -> float:
	return data.snow_depth_at(x, z) if winter else 0.0


## Boden samt Schnee.
func top_at(x: float, z: float) -> float:
	return data.height_at(x, z) + snow_depth_at(x, z)


func set_winter(value: bool) -> void:
	winter = value
	material.set_shader_parameter("winter", 1.0 if value else 0.0)


func apply_quality(profile: Dictionary) -> void:
	material.set_shader_parameter("use_normal_maps", profile["normal_maps"])
	material.set_shader_parameter("half_cells", float(profile["ground_cells"]))
	clipmap.rebuild(profile["ground_cells"])
