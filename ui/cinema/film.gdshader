shader_type canvas_item;
// Dunkle Ränder und feines Filmkorn. Liest das Bild nicht aus, kostet deshalb fast nichts.

uniform float strength = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 away = (UV - 0.5) * vec2(1.05, 0.95);
	float edge = smoothstep(0.30, 0.82, length(away));
	float grain = hash(floor(FRAGCOORD.xy / 1.5) + floor(TIME * 18.0) * 7.31) - 0.5;
	float dark = edge * 0.40;
	float dust = abs(grain) * 0.055;
	COLOR = vec4(vec3(step(0.0, grain) * dust / max(dark + dust, 0.0001)), (dark + dust) * strength);
}
