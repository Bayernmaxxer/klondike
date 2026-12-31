shader_type canvas_item;
// Unerforschtes bleibt leeres Papier mit ausgefranstem Rand.

uniform sampler2D known : filter_linear, repeat_disable;
uniform sampler2D paper : filter_linear_mipmap, repeat_enable;

void fragment() {
	float wave = texture(paper, UV * 2.3).r - 0.5 + 0.5 * (texture(paper, UV * 9.0).r - 0.5);
	float seen = smoothstep(0.30, 0.62, texture(known, UV).r + wave * 0.9);
	vec3 blank = vec3(0.80, 0.72, 0.56) * (0.86 + 0.2 * texture(paper, UV * 3.0).r);
	float rim = smoothstep(0.0, 0.5, seen) * (1.0 - smoothstep(0.5, 1.0, seen));
	COLOR = vec4(mix(blank, vec3(0.45, 0.33, 0.20), rim * 0.35), 1.0 - seen + rim * 0.2);
}
