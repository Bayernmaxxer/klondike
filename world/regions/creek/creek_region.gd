class_name CreekRegion
extends Node3D
## Das Goldbach-Tal: baut Gelände, Wasser, Wald, Licht und setzt die Figur hinein.

signal built
signal progress_changed(value: float)

var shape := CreekShape.new()
var terrain := Terrain.new()
var vegetation := Vegetation.new()
var snow := Snow.new()
var water := Water.new()
var player: Player
var camera_rig := CameraRig.new()
var controls: ControlInput
var is_built := false

var _sun := DirectionalLight3D.new()
var _environment := Environment.new()
var _sky_material := ShaderMaterial.new()
var _winter_shown := -1


func _ready() -> void:
	_add_light()
	add_child(terrain)
	await terrain.build(shape, progress_changed.emit)
	water.build(shape, 640.0)
	add_child(water)
	add_child(vegetation)
	vegetation.build(shape, terrain.field)
	_add_player()
	add_child(snow)
	snow.build(self)
	player.stepped.connect(snow.step)
	Settings.changed.connect(_apply_quality)
	Settings.changed.connect(_apply_season)
	get_window().size_changed.connect(_apply_quality)
	_apply_quality()
	_apply_season()
	progress_changed.emit(1.0)
	is_built = true
	built.emit()


func use_controls(input: ControlInput) -> void:
	controls = input
	player.controls = input
	camera_rig.controls = input


func _process(_delta: float) -> void:
	if is_built:
		vegetation.update_focus(player.global_position)
		if terrain.winter:
			snow.update_focus(player.global_position, camera_rig.camera.global_position)


func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0


func _add_player() -> void:
	player = preload("res://actors/player/player.tscn").instantiate()
	player.shape = shape
	player.region = self
	var z := -40.0
	var x := shape.creek_x(z) + 13.0
	player.position = Vector3(x, terrain.field.height_at(x, z) + 0.1, z)
	add_child(player)
	camera_rig.yaw = 2.75
	add_child(camera_rig)
	camera_rig.ground_height = func(x: float, z: float) -> float:
		return terrain.field.height_at(x, z) + terrain.snow_depth_at(x, z)
	camera_rig.attach(player)
	player.camera_rig = camera_rig
	player.get_node("Model").rotation.y = camera_rig.yaw + PI


func _add_light() -> void:
	_sun.rotation = Vector3(-0.62, 2.25, 0)
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.05
	_sun.shadow_normal_bias = 1.5
	add_child(_sun)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var clouds := ImageTexture.create_from_image(noise.get_seamless_image(256, 256))
	_sky_material.shader = preload("res://world/sky/sky.gdshader")
	_sky_material.set_shader_parameter("clouds", clouds)
	var sky := Sky.new()
	sky.sky_material = _sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	_environment.fog_enabled = true
	_environment.fog_sun_scatter = 0.18
	_environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)


func _apply_quality() -> void:
	var profile := Quality.profile(Settings.quality)
	var viewport := get_viewport()
	viewport.scaling_3d_scale = Quality.render_scale(Settings.quality, get_window().size)
	viewport.msaa_3d = profile["msaa"]
	RenderingServer.directional_shadow_atlas_set_size(profile["shadow_size"], true)
	_sun.directional_shadow_max_distance = profile["shadow_distance"]
	_sun.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if profile["shadow_splits"] else DirectionalLight3D.SHADOW_ORTHOGONAL)
	snow.apply_quality(profile)
	terrain.apply_quality(profile)
	vegetation.apply_quality(profile)


func _apply_season() -> void:
	var winter := Settings.winter
	if _winter_shown == int(winter):
		return
	_winter_shown = int(winter)
	terrain.set_winter(winter)
	vegetation.set_winter(winter)
	water.material_override.set_shader_parameter("winter", 1.0 if winter else 0.0)
	snow.visible = winter
	_sun.rotation = Vector3(-0.42 if winter else -0.72, 2.25, 0)
	_sun.light_color = Color(1.0, 0.86, 0.70) if winter else Color(1.0, 0.92, 0.80)
	_sun.light_energy = 0.95 if winter else 1.25
	_environment.ambient_light_energy = 0.42 if winter else 0.55
	_environment.fog_light_color = Color(0.67, 0.72, 0.79) if winter else Color(0.62, 0.69, 0.77)
	_environment.fog_density = 0.0015 if winter else 0.0011
	_sky_material.set_shader_parameter("cover", 0.40 if winter else 0.50)
	_sky_material.set_shader_parameter("zenith", Color(0.30, 0.42, 0.58) if winter else Color(0.20, 0.36, 0.58))
