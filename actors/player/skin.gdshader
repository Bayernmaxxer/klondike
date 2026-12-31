shader_type spatial;
render_mode diffuse_burley;
// Haut. Alpha der Punktfarbe unter 1 heißt: Hier wächst Bart.
uniform vec3 beard_color : source_color = vec3(0.2, 0.13, 0.08);
uniform float beard : hint_range(0.0, 1.0) = 0.5;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;

void fragment() {
	float hairs = texture(detail, UV * 40.0).r;
	float amount = (1.0 - COLOR.a) * beard;
	ALBEDO = mix(COLOR.rgb, beard_color * (0.7 + 0.6 * hairs), clamp(amount * (0.8 + 0.4 * hairs), 0.0, 1.0));
	ROUGHNESS = mix(0.6, 0.9, amount);
	SPECULAR = 0.35;
}
