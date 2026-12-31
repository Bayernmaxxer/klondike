class_name Campfire
extends Node3D
## Lagerfeuer mit Flammen, Funken, Rauch und flackerndem Licht.

var _light := OmniLight3D.new()
var _flames: CPUParticles3D
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _time := randf() * 10.0
var _strength := 1.0


func _ready() -> void:
	Props.spawn("campfire", self)
	var dot := GradientTexture2D.new()
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.gradient = Gradient.new()
	dot.gradient.set_color(0, Color.WHITE)
	dot.gradient.set_color(1, Color(1, 1, 1, 0))
	_flames = _emitter(dot, 34, 0.75, true)
	_flames.emission_sphere_radius = 0.17
	_flames.initial_velocity_min = 0.6
	_flames.initial_velocity_max = 1.25
	_flames.gravity = Vector3(0, 0.9, 0)
	_flames.scale_amount_min = 0.16
	_flames.scale_amount_max = 0.34
	_flames.color_ramp = _ramp([Color(1.0, 0.75, 0.30, 0.0), Color(1.0, 0.62, 0.20, 0.75), Color(0.95, 0.27, 0.05, 0.5), Color(0.4, 0.06, 0.0, 0.0)])
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.8))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.15))
	_flames.scale_amount_curve = shrink
	_sparks = _emitter(dot, 9, 1.6, true)
	_sparks.initial_velocity_min = 0.9
	_sparks.initial_velocity_max = 2.1
	_sparks.spread = 28.0
	_sparks.gravity = Vector3(0.25, 0.2, 0)
	_sparks.scale_amount_min = 0.012
	_sparks.scale_amount_max = 0.026
	_sparks.color_ramp = _ramp([Color(1.0, 0.8, 0.4, 1.0), Color(1.0, 0.45, 0.12, 0.9), Color(0.8, 0.2, 0.0, 0.0)])
	_smoke = _emitter(dot, 16, 4.2, false)
	_smoke.position.y = 0.6
	_smoke.initial_velocity_min = 0.5
	_smoke.initial_velocity_max = 0.8
	_smoke.gravity = Vector3(0.10, 0.12, 0.04)
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.2
	_smoke.color_ramp = _ramp([Color(0.3, 0.3, 0.32, 0.0), Color(0.42, 0.42, 0.45, 0.16), Color(0.6, 0.6, 0.63, 0.0)])
	_light.light_color = Color(1.0, 0.56, 0.22)
	_light.omni_range = 11.0
	_light.omni_attenuation = 1.3
	_light.position.y = 0.75
	add_child(_light)


## 0 = Glut, 1 = volles Feuer.
func set_strength(value: float) -> void:
	_strength = value
	for emitter: CPUParticles3D in [_flames, _sparks, _smoke]:
		emitter.emitting = value > 0.0


func _process(delta: float) -> void:
	_time += delta
	var flicker := 0.86 + 0.09 * sin(_time * 11.0) + 0.07 * sin(_time * 17.3 + 1.0) + 0.05 * sin(_time * 29.0)
	_light.light_energy = 2.6 * flicker * lerpf(0.35, 1.0, _strength) * float(_strength > 0.0)


func _emitter(texture: Texture2D, amount: int, lifetime: float, glowing: bool) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	var quad := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	if glowing:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = material
	particles.mesh = quad
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.1
	particles.direction = Vector3.UP
	particles.spread = 12.0
	particles.position.y = 0.12
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_range_end = 120.0
	add_child(particles)
	return particles


static func _ramp(colors: Array) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(range(colors.size()).map(func(i: int) -> float: return float(i) / (colors.size() - 1)))
	gradient.colors = PackedColorArray(colors)
	return gradient
