shader_type spatial;
// Menschenkette: Farben stehen an den Punkten, der Mantel bekommt je Person einen eigenen Ton.

varying vec3 coat;
varying vec3 up;

void vertex() {
	float id = INSTANCE_CUSTOM.x;
	coat = mix(mix(vec3(0.16, 0.13, 0.10), vec3(0.10, 0.12, 0.16), step(0.35, id)), vec3(0.24, 0.17, 0.10), step(0.72, id));
	coat *= 0.75 + 0.6 * fract(id * 7.31);
	up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float gray = step(abs(COLOR.r - COLOR.g) + abs(COLOR.g - COLOR.b), 0.03) * step(0.4, COLOR.r);
	vec3 color = mix(COLOR.rgb, coat, gray);
	// Etwas Schnee auf Schultern, Hut und Gepäck.
	color = mix(color, vec3(0.62, 0.66, 0.72), smoothstep(0.75, 0.98, normalize(up).y) * 0.55);
	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
