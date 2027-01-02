shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;

#include "res://world/terrain/region.gdshaderinc"

uniform sampler2D far_relief_map : filter_linear_mipmap, repeat_disable; // Normale x und z, Wald, Fels
uniform sampler2DArray colors : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // Gras, Erde, Kies, Fels
uniform sampler2DArray normals : filter_linear_mipmap, repeat_enable; // ebenso, dazu Schnee
uniform bool use_normal_maps = true;
uniform float half_cells = 96.0;
uniform float snow_line = 130.0;
uniform float winter = 0.0;
uniform float sea_ice = 0.0; // 1: Der Waldkanal trägt blankes Meereis.
uniform vec2 patch_center = vec2(0.0);
uniform float patch_radius = 0.0;

varying vec3 world;

void vertex() {
	float cell = length(MODEL_MATRIX[0].xyz);
	vec2 p = VERTEX.xz;
	vec2 off = abs(p - MODEL_MATRIX[3].xz);
	// Am Außenrand gleiten die Punkte auf das gröbere Gitter: keine Ritzen, kein Springen.
	float blend = smoothstep(0.78, 0.92, max(off.x, off.y) / (cell * half_cells));
	p -= fract(p / (2.0 * cell)) * 2.0 * cell * blend;
	float y = terrain_height(p);
	if (winter > 0.5) {
		// Unter der verformbaren Schneedecke bleibt der Boden unten, sonst trägt er den Schnee selbst.
		vec2 away = abs(p - patch_center);
		float outside = patch_radius > 0.0 ? smoothstep(patch_radius - 4.5, patch_radius - 2.5, max(away.x, away.y)) : 1.0;
		y += snow_depth(p) * outside;
	}
	VERTEX = vec3(p.x, y, p.y);
	world = VERTEX;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 uv = world.xz;
	float inside = step(max(abs(uv.x), abs(uv.y)), DATA_HALF - 1.0);
	vec4 near_ground = texture(ground_map, data_uv(uv));
	vec4 near_relief = texture(relief_map, data_uv(uv));
	vec4 far_relief = texture(far_relief_map, ((uv + FAR_HALF) / 32.0 + 0.5) / 513.0);
	vec3 n = unpack_normal(mix(far_relief.rg, near_relief.rg, inside));
	vec3 w = mix(vec3(0.0, far_relief.a, 0.35), near_ground.rgb, inside);
	float forest = mix(far_relief.b, near_relief.b, inside);
	float ice = smoothstep(0.35, 0.65, forest) * sea_ice;
	forest *= 1.0 - sea_ice;
	float away = distance(CAMERA_POSITION_WORLD, world);

	float macro = texture(colors, vec3(uv * 0.013, 1.0)).g + texture(colors, vec3(uv.yx * 0.0037, 1.0)).g;
	vec3 g = texture(colors, vec3(uv * 0.33, 0.0)).rgb;
	// Weitere Entfernung: große Kachel dazumischen, damit sich nichts sichtbar wiederholt.
	g = mix(g, texture(colors, vec3(uv.yx * 0.061, 0.0)).rgb, 0.45) * vec3(0.44, 0.50, 0.34);
	vec3 e = texture(colors, vec3(uv * 0.28, 1.0)).rgb * vec3(0.55, 0.53, 0.50);
	vec3 k = texture(colors, vec3(uv * 0.42, 2.0)).rgb * vec3(0.46, 0.47, 0.48);
	vec2 rock_uv = abs(n.x) > abs(n.z) ? world.zy : world.xy;
	vec3 r = mix(texture(colors, vec3(rock_uv * 0.11, 3.0)).rgb, texture(colors, vec3(rock_uv * 0.021, 3.0)).rgb, 0.4) * vec3(0.55, 0.56, 0.58);

	// Dunkle Stellen der Texturen setzen sich zuerst durch: natürliche Übergänge.
	float gw = smoothstep(0.25, 0.75, w.r + (dot(k, vec3(0.33)) - 0.25) * 0.8);
	float ew = smoothstep(0.2, 0.8, w.b + forest * 0.35 + (macro - 0.35) * 0.5);
	float rw = smoothstep(0.3, 0.7, w.g + (dot(r, vec3(0.33)) - 0.25) * 0.6);
	vec3 color = mix(mix(mix(g, e, ew), k, gw), r, rw);
	// Tundra: trockenes Braun statt Wiese.
	color = mix(color, dot(color, vec3(0.34, 0.50, 0.16)) * vec3(1.20, 0.98, 0.78), 0.85 * sea_ice);
	color *= 0.72 + macro * 0.75;

	// Meereis: dunkle, glatte Flächen mit hellen Rissen.
	if (ice > 0.0) {
		vec2 warp = vec2(texture(colors, vec3(uv * 0.011, 1.0)).r, texture(colors, vec3(uv.yx * 0.013, 1.0)).g) * 9.0;
		float veins = abs(texture(colors, vec3((uv + warp * 3.0) * 0.045, 1.0)).g - 0.33);
		float crack = 1.0 - smoothstep(0.0, 0.022 + away * 0.0004, veins);
		vec3 blue = mix(vec3(0.10, 0.19, 0.25), vec3(0.30, 0.42, 0.50), smoothstep(0.45, 0.95, macro + (texture(colors, vec3(uv * 0.19, 1.0)).g - 0.3)));
		color = mix(color, mix(blue, vec3(0.60, 0.68, 0.74), crack * 0.45), ice);
	}
	float snow = smoothstep(snow_line, snow_line + 90.0, world.y + macro * 70.0 - 20.0) * smoothstep(0.55, 0.8, n.y + macro * 0.15);
	// Hoch oben bläst der Wind Grate und Flanken frei.
	float high = 0.26 * smoothstep(110.0, 420.0, world.y);
	float cover = smoothstep(0.46 + high, 0.64 + high, n.y + (macro - 0.35) * 0.45 + (dot(r, vec3(0.33)) - 0.2) * 0.4);
	// Am Ufer dieselbe Kante wie die verformbare Schneedecke.
	cover *= mix(1.0, smoothstep(0.018, 0.042, near_ground.a * SNOW_MAX + (macro - 0.35) * 0.05), inside * (1.0 - high * 2.0));
	snow = mix(snow, cover, winter);
	color = mix(color, SNOW_COLOR * (0.94 + 0.12 * macro), snow);
	// Wald, der zu weit weg für einzelne Bäume ist, dunkelt den Hang ab.
	float beyond = smoothstep(1100.0, 2300.0, max(abs(uv.x), abs(uv.y)));
	color = mix(color, vec3(0.075, 0.095, 0.085), forest * mix(0.0, 0.72, beyond) * smoothstep(0.15, 0.55, forest + macro - 0.35));
	ALBEDO = color;
	float bare = ice * (1.0 - snow);
	ROUGHNESS = mix(mix(0.95, 0.8, gw), 0.22, bare);
	SPECULAR = mix(0.25, 0.55, bare);
	if (use_normal_maps) {
		vec2 d = mix(texture(normals, vec3(uv * 0.33, 0.0)).xy, texture(normals, vec3(uv * 0.28, 1.0)).xy, ew);
		d = mix(d, texture(normals, vec3(uv * 0.42, 2.0)).xy, gw);
		d = mix(d, texture(normals, vec3(rock_uv * 0.11, 3.0)).xy, rw);
		d = mix(d, texture(normals, vec3(uv * 0.35, 4.0)).xy, snow);
		n.xz += (d * 2.0 - 1.0) * vec2(1.0, -1.0) * mix(0.8, 0.28, max(snow, ice)) * smoothstep(160.0, 30.0, away);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n), 0.0)).xyz);
}
