shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://world/snow/snow_common.gdshaderinc"

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D earth_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_maps = true;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float snow_line = 105.0;
uniform float winter = 0.0;
uniform vec2 patch_center = vec2(0.0);
uniform float patch_radius = 0.0;

varying vec3 world;
varying vec3 world_normal;

void vertex() {
	if (winter > 0.5 && max(abs(VERTEX.x), abs(VERTEX.z)) <= DATA_HALF) {
		// Unter der verformbaren Schneedecke bleibt der Boden unten, sonst trägt er den Schnee selbst.
		vec2 away = abs(VERTEX.xz - patch_center);
		float outside = patch_radius > 0.0 ? smoothstep(patch_radius - 4.5, patch_radius - 2.5, max(away.x, away.y)) : 1.0;
		VERTEX.y += surface_at(VERTEX.xz).g * outside;
	}
	world = VERTEX;
	world_normal = NORMAL;
	TANGENT = -normalize(cross(NORMAL, vec3(0.0, 0.0, 1.0)));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec2 uv = world.xz;
	vec3 w = COLOR.rgb;
	float macro = texture(earth, uv * 0.013).g + texture(earth, uv.yx * 0.0037).g;
	vec3 g = texture(grass, uv * 0.33).rgb;
	// Weitere Entfernung: große Kachel dazumischen, damit sich nichts sichtbar wiederholt.
	g = mix(g, texture(grass, uv.yx * 0.061).rgb, 0.45) * vec3(0.44, 0.50, 0.34);
	vec3 e = texture(earth, uv * 0.28).rgb * vec3(0.55, 0.53, 0.50);
	vec3 k = texture(gravel, uv * 0.42).rgb * vec3(0.46, 0.47, 0.48);
	vec2 rock_uv = abs(world_normal.x) > abs(world_normal.z) ? world.zy : world.xy;
	vec3 r = mix(texture(rock, rock_uv * 0.11).rgb, texture(rock, rock_uv * 0.021).rgb, 0.4) * vec3(0.55, 0.56, 0.58);

	// Dunkle Stellen der Texturen setzen sich zuerst durch: natürliche Übergänge.
	float gw = smoothstep(0.25, 0.75, w.r + (dot(k, vec3(0.33)) - 0.25) * 0.8);
	float ew = smoothstep(0.2, 0.8, w.b + (macro - 0.35) * 0.5);
	float rw = smoothstep(0.3, 0.7, w.g + (dot(r, vec3(0.33)) - 0.25) * 0.6);
	vec3 color = mix(mix(mix(g, e, ew), k, gw), r, rw);
	color *= 0.72 + macro * 0.75;

	float snow = smoothstep(snow_line, snow_line + 55.0, world.y + macro * 60.0 - 20.0) * smoothstep(0.55, 0.8, world_normal.y + macro * 0.15);
	// Hoch oben bläst der Wind Grate und Flanken frei.
	float high = 0.44 * smoothstep(60.0, 210.0, world.y);
	float cover = smoothstep(0.44 + high, 0.62 + high, world_normal.y + (macro - 0.35) * 0.45 + (dot(r, vec3(0.33)) - 0.2) * 0.4);
	cover *= 1.0 - 0.85 * smoothstep(0.80, 1.05, w.r + (dot(k, vec3(0.33)) - 0.18) * 0.8);
	snow = mix(snow, cover, winter);
	color = mix(color, SNOW_COLOR, snow);
	ALBEDO = color;
	ROUGHNESS = mix(0.95, 0.8, gw);
	SPECULAR = 0.25;
	if (use_normal_maps) {
		vec3 n = mix(texture(grass_n, uv * 0.33).rgb, texture(earth_n, uv * 0.28).rgb, ew);
		n = mix(n, texture(gravel_n, uv * 0.42).rgb, gw);
		n = mix(n, texture(rock_n, rock_uv * 0.11).rgb, rw);
		n = mix(n, texture(snow_n, uv * 0.35).rgb, snow);
		NORMAL_MAP = n;
		NORMAL_MAP_DEPTH = mix(0.9, 0.35, snow);
	}
}
