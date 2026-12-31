shader_type spatial;
render_mode diffuse_burley, cull_disabled;
// Gebäude und Werkzeuge. Schnee legt sich auf alles, was nach oben zeigt.

uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness = 0.9;
uniform float metallic = 0.0;
uniform float snow_share = 1.0;
global uniform float snow_cover;

varying vec3 world_normal;
varying vec3 world_position;

void vertex() {
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 t = texture(albedo, UV).rgb;
	float light = dot(t, vec3(0.3, 0.6, 0.1));
	float wave = sin(world_position.x * 5.1 + world_position.z * 2.3) * sin(world_position.z * 4.3 - world_position.x) * 0.08;
	float cap = smoothstep(0.62, 0.80, world_normal.y * (FRONT_FACING ? 1.0 : -1.0) + wave + (light - 0.25) * 0.25) * snow_cover * snow_share;
	ALBEDO = mix(t * tint, vec3(0.62, 0.66, 0.72), cap);
	ROUGHNESS = mix(roughness, 0.95, cap);
	METALLIC = metallic * (1.0 - cap);
	SPECULAR = 0.3;
}
