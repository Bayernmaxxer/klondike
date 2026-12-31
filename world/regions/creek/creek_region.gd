class_name CreekRegion
extends Node3D
## Die Hauptregion am Klondike: lädt Landschaft, Wasser, Wald, Licht und setzt die Figur hinein.

signal built
signal progress_changed(value: float)
signal place_entered(place_name: String)

const DATA_FOLDER := "res://world/regions/creek/data"

var data: RegionData
var terrain := Terrain.new()
var vegetation := Vegetation.new()
var snow := Snow.new()
var post := TradingPost.new()
var water := Node3D.new()
var player: Player
var camera_rig := CameraRig.new()
var controls: ControlInput
var is_built := false

var _sun := DirectionalLight3D.new()
var _environment := Environment.new()
var _sky_material := ShaderMaterial.new()
var _winter_shown := -1
var _water_material := ShaderMaterial.new()
var _place := -1


func _ready() -> void:
	_add_light()
	var budget := FrameBudget.new(get_tree())
	await budget.next_frame()
	data = RegionData.load_from(DATA_FOLDER)
	progress_changed.emit(0.35)
	await budget.next_frame()
	add_child(terrain)
	terrain.build(data)
	_add_water()
	progress_changed.emit(0.5)
	await budget.next_frame()
	add_child(vegetation)
	await vegetation.build(data, budget)
	progress_changed.emit(0.8)
	await budget.next_frame()
	add_child(post)
	post.build(self)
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
		terrain.update_focus(player.global_position)
		vegetation.update_focus(player.global_position)
		_check_place()
		if terrain.winter:
			snow.update_focus(player.global_position, camera_rig.camera.global_position)


func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0


## Setzt die Figur an einen der besonderen Orte.
func travel_to(index: int) -> void:
	travel_to_point(data.places[index]["x"], data.places[index]["z"])


func travel_to_point(x: float, z: float) -> void:
	player.global_position = Vector3(x, terrain.top_at(x, z) + 0.1, z)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	terrain.update_focus(player.global_position)
	camera_rig.snap()
	_place = -1


func _check_place() -> void:
	var here := data.place_at(player.global_position.x, player.global_position.z)
	if here >= 0 and here != _place:
		place_entered.emit(data.places[here]["name"])
	_place = here


func _add_water() -> void:
	_water_material.shader = preload("res://world/water/water.gdshader")
	_water_material.set_shader_parameter("waves", preload("res://assets/nature/ground_gravel_n.png"))
	for path: Dictionary in data.waters:
		var stream := Water.new()
		stream.build(data, path, _water_material)
		water.add_child(stream)
	add_child(water)


func _add_player() -> void:
	player = preload("res://actors/player/player.tscn").instantiate()
	player.region = self
	var start: Dictionary = data.places[0]
	player.position = Vector3(start["x"], data.height_at(start["x"], start["z"]) + 0.1, start["z"])
	add_child(player)
	terrain.update_focus(player.position)
	camera_rig.yaw = 2.75
	add_child(camera_rig)
	camera_rig.ground_height = terrain.top_at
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
	_water_material.set_shader_parameter("winter", 1.0 if winter else 0.0)
	snow.visible = winter
	RenderingServer.global_shader_parameter_set("snow_cover", 1.0 if winter else 0.0)
	_sun.rotation = Vector3(-0.42 if winter else -0.72, 2.25, 0)
	_sun.light_color = Color(1.0, 0.86, 0.70) if winter else Color(1.0, 0.92, 0.80)
	_sun.light_energy = 0.78 if winter else 1.05
	_environment.ambient_light_energy = 0.42 if winter else 0.55
	_environment.fog_light_color = Color(0.67, 0.72, 0.79) if winter else Color(0.62, 0.69, 0.77)
	_environment.fog_density = 0.00042 if winter else 0.00032
	_sky_material.set_shader_parameter("cover", 0.40 if winter else 0.50)
	_sky_material.set_shader_parameter("zenith", Color(0.30, 0.42, 0.58) if winter else Color(0.20, 0.36, 0.58))
