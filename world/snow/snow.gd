class_name Snow
extends Node3D
## Schneedecke rund um die Figur mit bleibenden Spuren, dazu Schneestaub und Schneefall.

const INNER_CELL := 0.0625
const OUTER_CELL := 0.25
## Der Wind weht immer aus derselben Richtung.
const WIND := Vector3(0.891, 0.0, 0.454)

var tracks: SnowTracks

var _region: CreekRegion
var _texture: ImageTexture
var _material := ShaderMaterial.new()
var _inner := MeshInstance3D.new()
var _outer := MeshInstance3D.new()
var _flakes := MultiMeshInstance3D.new()
var _flake_material := ShaderMaterial.new()
var _puffs: Array[CPUParticles3D] = []
var _next_puff := 0
var _breath: CPUParticles3D
var _last_step := {}
var _flake_limit := 1600
var _snowfall := 0.0
var _drift := Vector3.ZERO
## Schneeschwaden, die im Sturm über den Boden jagen.
var _veils: CPUParticles3D


func build(region: CreekRegion) -> void:
	_region = region
	_material.shader = preload("res://world/snow/snow.gdshader")
	region.data.apply_to(_material)
	_material.set_shader_parameter("detail_n", preload("res://assets/nature/snow_n.png"))
	for node: MeshInstance3D in [_inner, _outer]:
		node.material_override = _material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(node)
	var dot := soft_dot()
	for i in 6:
		var puff := _particles(dot, 16, 0.75, Color(0.93, 0.95, 1.0, 0.75))
		puff.one_shot = true
		puff.explosiveness = 0.95
		puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		puff.emission_sphere_radius = 0.1
		puff.spread = 55.0
		puff.gravity = Vector3(0, -4.2, 0)
		puff.scale_amount_min = 0.035
		puff.scale_amount_max = 0.11
		_puffs.append(puff)
	_breath = _particles(dot, 10, 1.5, Color(0.95, 0.97, 1.0, 0.13))
	_breath.one_shot = true
	_breath.explosiveness = 0.6
	_breath.initial_velocity_min = 0.35
	_breath.initial_velocity_max = 0.6
	_breath.damping_min = 0.4
	_breath.damping_max = 0.5
	_breath.spread = 12.0
	_breath.gravity = Vector3(0, 0.12, 0)
	_breath.scale_amount_min = 0.09
	_breath.scale_amount_max = 0.2
	_veils = _particles(dot, 46, 1.9, Color(0.90, 0.93, 0.98, 0.20))
	_veils.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_veils.emission_box_extents = Vector3(15, 0.9, 15)
	_veils.direction = Vector3(WIND.x, 0.02, WIND.z)
	_veils.spread = 5.0
	_veils.gravity = Vector3.ZERO
	_veils.scale_amount_min = 2.2
	_veils.scale_amount_max = 5.0
	var timer := Timer.new()
	timer.wait_time = 3.4
	timer.autostart = true
	timer.timeout.connect(_exhale)
	add_child(timer)
	_build_flakes()


func apply_quality(profile: Dictionary) -> void:
	var old := tracks
	if old == null or old.span != profile["snow_span"]:
		tracks = SnowTracks.new(profile["snow_span"], profile["snow_pixels"])
		if old:
			old.copy_to(tracks)
		tracks.move_focus(_flat(_region.player.global_position))
		_texture = ImageTexture.create_from_image(tracks.image)
		_material.set_shader_parameter("tracks", _texture)
		_material.set_shader_parameter("track_span", tracks.span)
		_material.set_shader_parameter("track_texel", tracks.span / tracks.pixels)
	var radius := floorf(tracks.valid_radius())
	var inner: float = profile["snow_inner"]
	_inner.mesh = _grid(inner, INNER_CELL * profile["snow_step"], 0.0)
	_outer.mesh = _grid(radius, OUTER_CELL, inner - OUTER_CELL)
	for node: MeshInstance3D in [_inner, _outer]:
		node.custom_aabb = AABB(Vector3(-radius, -80, -radius), Vector3(radius * 2, 260, radius * 2))
	_region.terrain.material.set_shader_parameter("patch_radius", radius)
	_flake_limit = profile["flakes"]
	_veils.amount = clampi(_flake_limit / 35, 18, 60)


func update_focus(focus: Vector3, camera: Vector3) -> void:
	var snapped_focus := Vector3(snappedf(focus.x, OUTER_CELL), 0, snappedf(focus.z, OUTER_CELL))
	_inner.global_position = snapped_focus
	_outer.global_position = snapped_focus
	_region.terrain.material.set_shader_parameter("patch_center", _flat(snapped_focus))
	tracks.move_focus(_flat(focus))
	if tracks.dirty:
		tracks.dirty = false
		_texture.update(tracks.image)
	_flake_material.set_shader_parameter("center", camera)
	_veils.global_position = Vector3(camera.x, focus.y + 0.9, camera.z) - WIND * 9.0


## `amount` = Stärke des Schneefalls, `storm` = Stärke des Sturms samt Böen (je 0 bis 1).
func set_weather(amount: float, wind: float, storm := 0.0) -> void:
	_snowfall = lerpf(_snowfall, amount, 0.02)
	_flakes.multimesh.visible_instance_count = mini(_flakes.multimesh.instance_count, int(_flake_limit * _snowfall * (1.0 + 0.9 * storm)))
	var speed := 0.617 * wind * (1.0 + 2.4 * storm)
	_drift += (WIND * speed + Vector3.DOWN * (1.0 + 0.25 * wind)) * get_process_delta_time()
	_flake_material.set_shader_parameter("drift", _drift)
	_flake_material.set_shader_parameter("streak", (WIND * speed + Vector3.DOWN * 1.6) * 0.1 * storm)
	_flake_material.set_shader_parameter("size", 1.0 + 0.55 * storm)
	_veils.emitting = storm > 0.15
	_veils.initial_velocity_min = 7.0 + 5.0 * storm
	_veils.initial_velocity_max = 10.0 + 8.0 * storm


## Ein Fuß setzt auf: Abdruck, Schleifspur vom letzten Schritt desselben Fußes und Schneestaub.
func step(side: String, foot: Vector3, direction: Vector3, speed: float) -> void:
	var depth := _region.terrain.snow_depth_at(foot.x, foot.z)
	if depth < 0.02:
		_last_step.erase(side)
		return
	var here := _flat(foot)
	var heading := _flat(direction)
	var fresh := tracks.compression_at(here) < 0.35
	tracks.press(here + heading * 0.05, heading, Vector2(0.075, 0.17), 1.0)
	if _last_step.has(side) and depth > 0.1:
		# Im tiefen Schnee schleift der Fuß kurz vor dem Aufsetzen und nach dem Abheben.
		var before: Vector2 = _last_step[side]
		if before.distance_to(here) < 3.5:
			tracks.press(here - heading * 0.26, heading, Vector2(0.045, 0.13), 0.28)
			tracks.press(before + heading * 0.30, heading, Vector2(0.045, 0.13), 0.32)
	_last_step[side] = here
	if fresh or speed > 3.0:
		var puff := _puffs[_next_puff]
		_next_puff = (_next_puff + 1) % _puffs.size()
		puff.global_position = foot + Vector3.UP * depth * 0.8
		puff.direction = (direction + Vector3.UP * 0.9).normalized()
		puff.initial_velocity_min = 0.35 + speed * 0.14
		puff.initial_velocity_max = 0.9 + speed * 0.34
		puff.restart()


func _exhale() -> void:
	if not visible or _region.player == null:
		return
	_breath.global_transform = _region.player.mouth()
	_breath.direction = Vector3(0, 0, 1)
	_breath.restart()


func _build_flakes() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.04
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad
	multi.instance_count = 2600
	for i in multi.instance_count:
		multi.set_instance_custom_data(i, Color(random.randf(), random.randf(), random.randf(), random.randf()))
	_flake_material.shader = preload("res://world/snow/flakes.gdshader")
	_flakes.multimesh = multi
	_flakes.material_override = _flake_material
	_flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flakes.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000))
	add_child(_flakes)


func _particles(texture: Texture2D, amount: int, lifetime: float, color: Color) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	var quad := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	material.roughness = 1.0
	quad.material = material
	particles.mesh = quad
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = lifetime
	particles.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	particles.color_ramp = fade
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(particles)
	return particles


static func soft_dot() -> Texture2D:
	var texture := GradientTexture2D.new()
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	texture.gradient = gradient
	return texture


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Quadratisches Gitter. Mit `hole` bleibt die Mitte frei.
static func _grid(half: float, cell: float, hole: float) -> ArrayMesh:
	var n := roundi(2.0 * half / cell)
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for row in n + 1:
		for column in n + 1:
			vertices.append(Vector3(column * cell - half, 0, row * cell - half))
	for row in n:
		for column in n:
			var middle := Vector2(column + 0.5, row + 0.5) * cell - Vector2.ONE * half
			if maxf(absf(middle.x), absf(middle.y)) < hole:
				continue
			var i := row * (n + 1) + column
			indices.append_array([i, i + 1, i + n + 1, i + 1, i + n + 2, i + n + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
