shader_type spatial;
render_mode cull_disabled;
// Raben als kleine dunkle Flächen: Flügel schlagen, dann segeln sie wieder.

void vertex() {
	float phase = float(INSTANCE_ID) * 1.7;
	float beat = sin(TIME * 7.5 + phase) * smoothstep(-0.2, 0.5, sin(TIME * 0.7 + phase * 2.3));
	float wing = abs(VERTEX.x);
	VERTEX.y += wing * (0.22 + beat * 0.75);
}

void fragment() {
	ALBEDO = vec3(0.012, 0.012, 0.016);
	ROUGHNESS = 0.6;
}
