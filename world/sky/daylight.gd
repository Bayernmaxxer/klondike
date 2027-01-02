class_name Daylight
extends Node3D
## Sonne, Mond, Himmel, Umgebungslicht und Nebel je nach Uhrzeit und Wetter.

## Himmel und Umgebungslicht werden nur so oft neu berechnet (Sekunden).
const SKY_STEP := 0.25

var light := DirectionalLight3D.new()
var environment := Environment.new()

## Hoher Norden im Winter: Die Sonne streift mittags nur den Horizont.
var polar := false

var _material := ShaderMaterial.new()
var _fog := 0.0
var _since := 99.0
var _shift := Vector2.ZERO
var _aurora_time := 0.0
var _underground := false


func _ready() -> void:
	light.shadow_enabled = true
	light.shadow_bias = 0.05
	light.shadow_normal_bias = 1.5
	add_child(light)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	_material.shader = preload("res://world/sky/sky.gdshader")
	_material.set_shader_parameter("clouds", ImageTexture.create_from_image(noise.get_seamless_image(256, 256)))
	var sky := Sky.new()
	sky.sky_material = _material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.fog_enabled = true
	environment.fog_sun_scatter = 0.18
	environment.fog_sky_affect = 0.0
	_apply_look()
	Settings.changed.connect(_apply_look)
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


## Kinolook: etwas mehr Kontrast und Farbe, helles Licht strahlt aus.
func _apply_look() -> void:
	var film: bool = Settings.film and Settings.quality > Quality.Level.LOW
	environment.adjustment_enabled = film
	environment.adjustment_contrast = 1.07
	environment.adjustment_saturation = 1.12
	environment.glow_enabled = film
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.03
	environment.glow_hdr_threshold = 1.05


func set_underground(value: bool) -> void:
	_underground = value
	light.visible = not value
	_since = SKY_STEP
	environment.background_mode = Environment.BG_COLOR if value else Environment.BG_SKY
	environment.background_color = Color(0.01, 0.01, 0.015)
	if value:
		environment.ambient_light_color = Color(0.40, 0.48, 0.60)
		environment.ambient_light_energy = 0.26
		environment.fog_light_color = Color(0.015, 0.018, 0.025)
		environment.fog_density = 0.022
		environment.fog_sky_affect = 0.0


func set_indoors() -> void:
	environment.ambient_light_color = Color(1.0, 0.86, 0.70)
	environment.ambient_light_energy = 0.42
	environment.fog_density = 0.0


## Sonnenhöhe an diesem Ort. `sun` kommt von der Uhr.
func elevation(sun: float) -> float:
	return sun * 0.50 - 0.28 if polar else sun


## Böen im Schneesturm machen die Luft mal dichter, mal klarer.
func thicken(factor: float) -> void:
	if not _underground:
		environment.fog_density = _fog * factor


## Stärke des Nordlichts, in etwa jeder zweiten klaren Nacht.
static func aurora_at(hour: float, day: int, clouds: float, in_north := false) -> float:
	var active := 1.0 if in_north or hash(day if hour > 12.0 else day - 1) % 100 < 55 else 0.15
	var height := GameClock.sun_at(hour) * 0.50 - 0.28 if in_north else GameClock.sun_at(hour)
	return active * (1.0 - smoothstep(-0.16, 0.30 if not in_north else 0.06, height)) * (1.0 - smoothstep(0.2, 0.7, clouds))


func show_time(hour: float, day: int, weather: Dictionary, winter: bool, delta: float, at_once := false) -> void:
	_shift += Vector2(0.0009, 0.0004) * weather["wind"] * delta
	_aurora_time += delta
	_since += delta
	if (_since < SKY_STEP and not at_once) or _underground:
		return
	_since = 0.0
	var height := elevation(GameClock.sun_at(hour))
	var bright := smoothstep(-0.16, 0.30, height)
	var golden: float = smoothstep(-0.12, 0.08, height) * (1.0 - smoothstep(0.12, 0.60, height)) * (1.0 - 0.8 * weather["clouds"])
	var clouds: float = weather["clouds"]
	var share := (hour - GameClock.SUNRISE) / (GameClock.SUNSET - GameClock.SUNRISE)
	var moon := Vector3(-0.72, -0.6 + 0.25 * sin(day * 1.7), 0)
	if height > -0.02:
		var peak := 0.52 if winter else 0.82
		light.rotation = Vector3(-asin(clampf(sin(peak) * height, 0.03, 1.0)), (0.5 - share) * 2.7, 0)
		light.light_color = Color(1.0, 0.91, 0.80).lerp(Color(1.0, 0.56, 0.28), golden)
		light.light_energy = (0.80 if winter else 1.05) * smoothstep(-0.02, 0.25, height) * weather["light"]
	else:
		light.rotation = moon
		light.light_color = Color(0.55, 0.70, 1.0)
		light.light_energy = 0.24 * smoothstep(-0.02, -0.3, height) * lerpf(1.0, 0.25, clouds)
	# Im Schneesturm gibt es keine Sonne, die Schatten wirft.
	light.shadow_opacity = 1.0 - 0.9 * smoothstep(15.0, 60.0, weather["fog"])
	var day_ambient := Color(0.62, 0.72, 0.88).lerp(Color(0.80, 0.68, 0.66), golden * 0.7)
	var overcast := Color(0.72, 0.76, 0.82)
	environment.ambient_light_color = Color(0.24, 0.31, 0.46).lerp(day_ambient.lerp(overcast, clouds), bright)
	environment.ambient_light_energy = lerpf(0.52, lerpf(0.46, 0.62, clouds) if winter else 0.62, bright)
	var zenith := Color(0.30, 0.42, 0.58) if winter else Color(0.20, 0.36, 0.58)
	zenith = zenith.lerp(Color(0.46, 0.50, 0.56), clouds * 0.8)
	var horizon := Color(0.72, 0.76, 0.79).lerp(Color(0.98, 0.66, 0.42), golden * 0.85).lerp(Color(0.62, 0.65, 0.69), clouds * 0.8)
	var night_zenith := Color(0.022, 0.035, 0.085).lerp(Color(0.05, 0.06, 0.09), clouds)
	var night_horizon := Color(0.07, 0.10, 0.18).lerp(Color(0.08, 0.10, 0.14), clouds)
	zenith = night_zenith.lerp(zenith, bright)
	horizon = night_horizon.lerp(horizon, bright)
	environment.fog_light_color = horizon.lerp(Color(0.67, 0.72, 0.79), 0.4 * bright)
	_fog = (0.00042 if winter else 0.00032) * weather["fog"]
	environment.fog_density = _fog
	# Bei dichtem Nebel verschwindet auch der Himmel.
	environment.fog_sky_affect = smoothstep(3.0, 14.0, weather["fog"])
	_material.set_shader_parameter("zenith", zenith)
	_material.set_shader_parameter("horizon", horizon)
	_material.set_shader_parameter("cloud_light", Color(0.10, 0.12, 0.17).lerp(Color(1.0, 0.97, 0.92).lerp(Color(1.0, 0.70, 0.50), golden), bright))
	_material.set_shader_parameter("cloud_shade", Color(0.04, 0.05, 0.08).lerp(Color(0.62, 0.66, 0.72).lerp(Color(0.60, 0.48, 0.52), golden), bright))
	_material.set_shader_parameter("clouds_amount", clouds)
	_material.set_shader_parameter("cloud_shift", _shift)
	_material.set_shader_parameter("night", 1.0 - bright)
	_material.set_shader_parameter("moon_direction", Basis.from_euler(moon).z)
	_material.set_shader_parameter("aurora", aurora_at(hour, day, clouds, polar))
	_material.set_shader_parameter("aurora_time", _aurora_time)
	Props.set_window_glow(1.0 - smoothstep(-0.05, 0.35, height))
