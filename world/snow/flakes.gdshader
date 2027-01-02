shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Alle Flocken leben in einem Würfel um die Kamera und laufen am Rand wieder hinein.
uniform vec3 center;
// Zurückgelegter Weg des Windes. Aufsummiert, damit Böen die Flocken nicht springen lassen.
uniform vec3 drift;
// Windrichtung mal Stärke, im Sturm werden die Flocken zu Strichen.
uniform vec3 streak = vec3(0.0);
uniform float size = 1.0;
const vec3 BOX = vec3(20.0, 12.0, 20.0);

varying float fade;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec3 p = r.xyz * BOX + drift * (0.75 + 0.5 * r.w);
	p.x += sin(TIME * (0.8 + r.w) + r.y * 40.0) * 0.35;
	p.z += cos(TIME * (0.7 + r.x) + r.z * 40.0) * 0.35;
	p = mod(p - center, BOX) - BOX * 0.5;
	fade = smoothstep(0.4, 1.6, length(p)) * smoothstep(10.0, 7.0, length(p));
	vec2 along = (VIEW_MATRIX * vec4(streak, 0.0)).xy;
	float pull = length(along);
	along = pull > 0.001 ? along / pull : vec2(0.0, 1.0);
	vec2 corner = vec2(along.y, -along.x) * VERTEX.x + along * VERTEX.y * (1.0 + 9.0 * pull);
	vec3 view = (VIEW_MATRIX * vec4(center + p, 1.0)).xyz + vec3(corner * size * (0.6 + 0.9 * r.w), 0.0);
	POSITION = PROJECTION_MATRIX * vec4(view, 1.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.92, 0.95, 1.0);
	ALPHA = smoothstep(1.0, 0.3, d) * fade * 0.85;
}
