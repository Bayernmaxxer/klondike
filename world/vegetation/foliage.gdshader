shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.03;
uniform float cutoff = 0.42;
uniform float snow = 0.0;

varying float variation;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	variation = fract(origin.x * 0.37 + origin.z * 0.71);
	float bend = max(VERTEX.y, 0.0) * sway;
	VERTEX.x += sin(TIME * 1.1 + origin.x * 0.21 + VERTEX.y * 0.25) * bend;
	VERTEX.z += cos(TIME * 0.9 + origin.z * 0.17 + VERTEX.y * 0.2) * bend * 0.6;
}

void fragment() {
	vec4 t = texture(albedo, UV);
	ALBEDO = t.rgb * tint * (0.78 + 0.44 * variation);
	// Schnee liegt büschelweise auf den Oberseiten der Äste.
	float lump = 0.6 * soft_noise(UV * vec2(11.0, 7.0) + variation * 30.0) + 0.4 * soft_noise(UV * vec2(31.0, 23.0) + variation * 70.0) + (FRONT_FACING ? 0.0 : -0.55);
	float cap = smoothstep(0.30, 0.62, lump) * step(UV.x, 0.8) * snow;
	ALBEDO = mix(ALBEDO, vec3(0.68, 0.72, 0.79), cap * 0.85);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 1.0;
}
