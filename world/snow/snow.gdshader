shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://world/snow/snow_common.gdshaderinc"

uniform sampler2D tracks : filter_linear, repeat_enable;
uniform sampler2D detail_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float track_span = 32.0;
uniform float track_texel = 0.03125;

varying vec3 world;
varying vec3 base_normal;
varying float depth;

float pressed(vec2 xz) {
	float t = (texture(tracks, xz / track_span).r - 0.50196) * 2.0;
	return t < 0.0 ? t * 0.74 : t * 0.4;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 here = surface_at(world.xz);
	depth = here.g;
	float d = 1.0;
	float gx = dot(surface_at(world.xz - vec2(d, 0.0)), vec2(1.0)) - dot(surface_at(world.xz + vec2(d, 0.0)), vec2(1.0));
	float gz = dot(surface_at(world.xz - vec2(0.0, d)), vec2(1.0)) - dot(surface_at(world.xz + vec2(0.0, d)), vec2(1.0));
	base_normal = normalize(vec3(gx, 2.0 * d, gz));
	VERTEX.y = here.r + here.g * (1.0 + pressed(world.xz)) + 0.012;
	NORMAL = base_normal;
}

void fragment() {
	// Zum Wasser hin läuft der Schnee unregelmäßig aus.
	float ragged = texture(detail_n, world.xz * 0.9).x + texture(detail_n, world.zx * 0.23).y - 1.0;
	if (depth + ragged * 0.05 < 0.03) {
		discard;
	}
	float e = track_texel;
	float left = pressed(world.xz - vec2(e, 0.0));
	float right = pressed(world.xz + vec2(e, 0.0));
	float back = pressed(world.xz - vec2(0.0, e));
	float front = pressed(world.xz + vec2(0.0, e));
	vec3 grain = texture(detail_n, world.xz * 0.35).xyz * 2.0 - 1.0;
	vec3 n = base_normal;
	n.xz += vec2(left - right, back - front) * depth / (2.0 * e) * 0.85;
	n.xz += grain.xy * vec2(1.0, -1.0) * 0.28;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n), 0.0)).xyz);
	float hollow = clamp(-(left + right + back + front) * 0.25, 0.0, 1.0);
	// Gepresster Schnee in der Spur wirkt dunkler und bläulicher.
	ALBEDO = mix(SNOW_COLOR, vec3(0.34, 0.41, 0.52), hollow * 0.75);
	// Vereinzelt glitzernde Kristalle.
	float spark = fract(sin(dot(floor(world.xz * 90.0), vec2(12.9898, 78.233))) * 43758.5453);
	ROUGHNESS = spark > 0.985 ? 0.25 : 0.82;
	SPECULAR = 0.35;
}
