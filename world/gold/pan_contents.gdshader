shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Inhalt der Goldpfanne: Wasser über Kies und schwarzem Sand, der sich beim Schwenken verlagert.

uniform sampler2D gravel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D waves : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float sand = 1.0;       // Rest an Kies
uniform float swirl = 0.0;      // Drehwinkel des Wassers
uniform vec2 tilt = vec2(0.0);  // Neigung, Länge 0 bis 1
uniform float churn = 0.0;      // Tempo des Schwenkens

varying vec2 place;

void vertex() {
	place = VERTEX.xz / 0.17;
}

vec2 turn(vec2 p, float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
}

void fragment() {
	float r = length(place);
	vec2 flow = turn(place, swirl * (1.35 - 0.6 * r));
	vec3 stones = texture(gravel, flow * 0.16 + 0.3).rgb;
	vec3 fine = texture(gravel, turn(place, swirl * 0.8) * 0.75).rgb;
	float grain = dot(fine, vec3(0.33));
	// Der Rest sammelt sich auf der tiefen Seite als Sichel.
	float side = dot(place, tilt) * (1.0 - sand * 0.6);
	float level = sand * 1.7 - 0.66 + side * 0.85 - r * 0.25 + (grain - 0.3) * 0.9;
	float cover = smoothstep(-0.12, 0.10, level);
	float coarse = smoothstep(0.55, 0.95, sand);
	vec3 black_sand = vec3(0.022, 0.021, 0.023) + fine * 0.10;
	vec3 material = mix(black_sand, stones * 0.75, coarse);
	material = mix(material, fine * vec3(0.42, 0.36, 0.28), smoothstep(0.25, 0.6, sand) * (1.0 - coarse) * 0.8);
	vec3 metal = vec3(0.30, 0.29, 0.275) * (0.7 + grain * 0.7);
	vec3 bottom = mix(metal, material, cover);
	// Trübes Wasser, solange viel Schlamm drin ist.
	vec3 mud = vec3(0.20, 0.17, 0.13);
	float murky = clamp(sand * 0.75 - 0.12, 0.0, 0.6) * (0.55 + 0.45 * churn);
	ALBEDO = mix(bottom, mud, murky);
	vec3 n = texture(waves, flow * 0.7).rgb * 2.0 - 1.0;
	vec3 local = normalize(vec3(n.x * (0.15 + churn * 0.5) - tilt.x * 0.12, 1.0, n.y * (0.15 + churn * 0.5) - tilt.y * 0.12));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(local, 0.0)).xyz);
	ROUGHNESS = 0.08;
	SPECULAR = 0.55;
}
