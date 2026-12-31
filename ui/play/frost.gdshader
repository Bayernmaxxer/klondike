shader_type canvas_item;
// Reif am Bildrand, wenn der Figur kalt ist.
uniform float amount = 0.0;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = max(length(p) * 0.78, max(abs(p.x), abs(p.y)) * 0.9);
	float crystal = texture(detail, UV * vec2(3.2, 1.8)).r + texture(detail, UV.yx * 6.0).g - 1.0;
	float frost = smoothstep(1.02 - amount * 0.42, 1.08, edge + crystal * 0.35);
	COLOR = vec4(0.86, 0.92, 1.0, frost * amount * 0.8);
}
