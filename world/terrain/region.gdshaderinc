// Landschaftsdaten aus RegionData für alle Shader, die auf dem Gelände liegen.
uniform highp sampler2D height_map : filter_nearest, repeat_disable;
uniform highp sampler2D far_height_map : filter_nearest, repeat_disable;
uniform sampler2D ground_map : filter_linear_mipmap, repeat_disable;     // Kies, Fels, Erde, Schneetiefe
uniform sampler2D relief_map : filter_linear_mipmap, repeat_disable;     // Normale x und z, Wald, Wassertiefe
const float DATA_HALF = 1024.0;
const float FAR_HALF = 8192.0;
const float SNOW_MAX = 0.6;
const vec3 SNOW_COLOR = vec3(0.62, 0.66, 0.72);

// Eigene Glättung, weil manche Geräte Fließkomma-Texturen nicht glätten können.
float smooth_height(highp sampler2D map, vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = p - floor(p);
	float a = texelFetch(map, i, 0).r;
	float b = texelFetch(map, i + ivec2(1, 0), 0).r;
	float c = texelFetch(map, i + ivec2(0, 1), 0).r;
	float d = texelFetch(map, i + ivec2(1, 1), 0).r;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float terrain_height(vec2 xz) {
	if (max(abs(xz.x), abs(xz.y)) < DATA_HALF) {
		return smooth_height(height_map, (xz + DATA_HALF) / 2.0);
	}
	return smooth_height(far_height_map, clamp((xz + FAR_HALF) / 32.0, vec2(0.0), vec2(511.99)));
}

vec2 data_uv(vec2 xz) {
	return ((xz + DATA_HALF) / 2.0 + 0.5) / 1025.0;
}

float snow_depth(vec2 xz) {
	return textureLod(ground_map, data_uv(xz), 0.0).a * SNOW_MAX * step(max(abs(xz.x), abs(xz.y)), DATA_HALF);
}

vec3 unpack_normal(vec2 packed) {
	vec2 n = packed * 2.0 - 1.0;
	n *= abs(n);
	return vec3(n.x, sqrt(max(0.05, 1.0 - dot(n, n))), n.y);
}
