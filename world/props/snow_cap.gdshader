shader_type spatial;
// Schneedecke auf Dächern. Schrumpft, wenn der Schnee weniger wird.

uniform sampler2D detail_n : hint_normal, filter_linear_mipmap, repeat_enable;
global uniform float snow_cover;

void vertex() {
	VERTEX.y -= (1.0 - snow_cover) * 0.32;
}

void fragment() {
	if (snow_cover < 0.12) {
		discard;
	}
	ALBEDO = vec3(0.62, 0.66, 0.72);
	NORMAL_MAP = texture(detail_n, UV).rgb;
	NORMAL_MAP_DEPTH = 0.5;
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
	EMISSION = vec3(0.10, 0.14, 0.20) * 0.10;
}
