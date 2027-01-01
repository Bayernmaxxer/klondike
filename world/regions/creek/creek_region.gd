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
var town := Town.new()
## Tr'ochëk an der Mündung, Ort der Tr'ondëk Hwëch'in.
var trochek := Town.new()
## Anlegestelle der Dampfer vor Dawson.
var landing := Town.new()
var daylight := Daylight.new()
var water := Node3D.new()
var player: Player
var camera_rig := CameraRig.new()
var controls: ControlInput
var is_built := false
## Im Stollen: Die Landschaft ist ausgeblendet.
var underground := false
## Bei Kamerafahrten: Diese Stelle statt der Figur bekommt feines Gelände und nahe Bäume.
var focus := Vector3.INF

var _winter_shown := -1
var _water_material := ShaderMaterial.new()
var _place := -1


func _ready() -> void:
	add_child(daylight)
	daylight.show_time(9.0, 1, Weather.TABLE["clear"], Settings.winter, 99.0)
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
	await budget.next_frame()
	add_child(town)
	town.build(self)
	trochek.file = "res://data/town/trochek.json"
	trochek.people_file = "res://data/npcs/trochek.json"
	add_child(trochek)
	trochek.build(self)
	landing.file = "res://data/town/landing.json"
	landing.people_file = "res://data/npcs/landing.json"
	add_child(landing)
	landing.build(self)
	progress_changed.emit(0.92)
	await budget.next_frame()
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
	if is_built and not underground:
		terrain.update_focus(player.global_position, focus)
		vegetation.update_focus(focus if focus.is_finite() else player.global_position)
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


## Alle Siedlungen mit Bewohnern.
func towns() -> Array[Town]:
	return [town, trochek, landing]


func set_underground(value: bool) -> void:
	underground = value
	daylight.set_underground(value)
	for part: Node3D in [terrain, vegetation, water, post, town, trochek, landing]:
		part.visible = not value
	snow.visible = not value and Settings.winter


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
	camera_rig.yaw = 0.55
	add_child(camera_rig)
	camera_rig.ground_height = func(x: float, z: float) -> float: return -INF if underground else terrain.top_at(x, z) + data.water_depth_at(x, z)
	camera_rig.attach(player)
	player.camera_rig = camera_rig
	player.get_node("Model").rotation.y = camera_rig.yaw + PI


func _apply_quality() -> void:
	var profile := Quality.profile(Settings.quality)
	var viewport := get_viewport()
	viewport.scaling_3d_scale = Quality.render_scale(Settings.quality, get_window().size)
	viewport.msaa_3d = profile["msaa"]
	RenderingServer.directional_shadow_atlas_set_size(profile["shadow_size"], true)
	daylight.light.directional_shadow_max_distance = profile["shadow_distance"]
	daylight.light.directional_shadow_mode = (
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
	snow.visible = winter and not underground
	RenderingServer.global_shader_parameter_set("snow_cover", 1.0 if winter else 0.0)
