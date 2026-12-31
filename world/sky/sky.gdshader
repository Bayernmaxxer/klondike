shader_type sky;

uniform vec3 zenith : source_color = vec3(0.20, 0.36, 0.58);
uniform vec3 horizon : source_color = vec3(0.72, 0.76, 0.79);
uniform float cover = 0.5;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon, zenith, pow(smoothstep(0.0, 0.75, up), 0.65));
	float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	color += LIGHT0_COLOR * (pow(sun, 900.0) * 8.0 + pow(sun, 24.0) * 0.22 + pow(sun, 4.0) * 0.08);
	if (EYEDIR.y > 0.01) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.18);
		float d = texture(clouds, uv * 0.11).r * 0.65 + texture(clouds, uv * 0.31 + 0.4).r * 0.35;
		float amount = smoothstep(cover, cover + 0.27, d) * smoothstep(0.01, 0.22, EYEDIR.y);
		vec3 lit = mix(vec3(0.62, 0.66, 0.72), vec3(1.0, 0.97, 0.92), smoothstep(0.9, 0.5, d) + pow(sun, 6.0) * 0.4);
		color = mix(color, lit, amount * 0.85);
	}
	COLOR = color;
}
