class_name Smoke
extends RefCounted
## Rauchfahnen für Schornsteine und Schachtfeuer.

static var _texture: GradientTexture2D


static func add(parent: Node3D, at: Vector3, thickness := 0.30) -> CPUParticles3D:
	if _texture == null:
		_texture = GradientTexture2D.new()
		_texture.width = 32
		_texture.height = 32
		_texture.fill = GradientTexture2D.FILL_RADIAL
		_texture.fill_from = Vector2(0.5, 0.5)
		_texture.fill_to = Vector2(0.5, 0.0)
		_texture.gradient = Gradient.new()
		_texture.gradient.set_color(0, Color.WHITE)
		_texture.gradient.set_color(1, Color(1, 1, 1, 0))
	var smoke := CPUParticles3D.new()
	var quad := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _texture
	quad.material = material
	smoke.mesh = quad
	smoke.amount = 14
	smoke.lifetime = 7.0
	smoke.preprocess = 7.0
	smoke.direction = Vector3.UP
	smoke.spread = 8.0
	smoke.initial_velocity_min = 0.5
	smoke.initial_velocity_max = 0.9
	smoke.gravity = Vector3(0.12, 0.05, 0.05)
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	smoke.scale_amount_curve = grow
	smoke.color_ramp = Gradient.new()
	smoke.color_ramp.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	smoke.color_ramp.colors = PackedColorArray([Color(0.75, 0.76, 0.8, 0.0), Color(0.75, 0.76, 0.8, thickness), Color(0.85, 0.86, 0.9, 0.0)])
	smoke.position = at
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.visibility_range_end = 260.0
	parent.add_child(smoke)
	return smoke
