// Gemeinsame Bausteine für alles, worauf Schnee liegt.
uniform highp sampler2D surface_data : filter_nearest, repeat_disable; // r = Höhe, g = Schneetiefe
const float DATA_HALF = 256.0;
const float DATA_CELL = 2.0;

// Eigene Glättung, weil manche Geräte Fließkomma-Texturen nicht glätten können.
vec2 surface_at(vec2 xz) {
	vec2 p = clamp((xz + DATA_HALF) / DATA_CELL, vec2(0.0), vec2(255.999));
	ivec2 i = ivec2(floor(p));
	vec2 f = p - floor(p);
	vec2 a = texelFetch(surface_data, i, 0).rg;
	vec2 b = texelFetch(surface_data, i + ivec2(1, 0), 0).rg;
	vec2 c = texelFetch(surface_data, i + ivec2(0, 1), 0).rg;
	vec2 d = texelFetch(surface_data, i + ivec2(1, 1), 0).rg;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

const vec3 SNOW_COLOR = vec3(0.62, 0.66, 0.72);
