shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float snow = 0.0;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 t = texture(albedo, UV).rgb;
	float cap = smoothstep(0.45, 0.72, world_normal.y + (t.g - 0.3) * 0.5) * snow;
	ALBEDO = mix(t * 0.85, vec3(0.70, 0.74, 0.80), cap);
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
