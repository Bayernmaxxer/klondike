shader_type sky;
// Himmel mit Tageslauf, Wolken, Sternen, Mond und Nordlicht. Werte setzt world/sky/daylight.gd.

uniform vec3 zenith : source_color = vec3(0.20, 0.36, 0.58);
uniform vec3 horizon : source_color = vec3(0.72, 0.76, 0.79);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.66, 0.72);
uniform float clouds_amount = 0.3;
uniform vec2 cloud_shift = vec2(0.0);
uniform float night = 0.0;
uniform float aurora = 0.0;
uniform float aurora_time = 0.0;
uniform vec3 moon_direction = vec3(0.3, 0.6, -0.5);
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

float star_field(vec3 dir) {
	vec3 a = abs(dir);
	vec2 uv = a.y > max(a.x, a.z) ? dir.xz / a.y : (a.x > a.z ? dir.yz / a.x + 5.0 : dir.xy / a.z + 9.0);
	vec2 cell = floor(uv * 90.0);
	vec2 f = fract(uv * 90.0) - 0.5;
	float r = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	vec2 shift = vec2(fract(r * 57.0), fract(r * 131.0)) * 0.6 - 0.3;
	return step(0.955, r) * smoothstep(0.16, 0.02, length(f - shift)) * (0.35 + 0.65 * fract(r * 911.0));
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon, zenith, pow(smoothstep(0.0, 0.75, up), 0.65));
	float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	float day = 1.0 - night;
	color += LIGHT0_COLOR * (pow(sun, 900.0) * 8.0 + pow(sun, 24.0) * 0.22 + pow(sun, 4.0) * 0.08) * day * (1.0 - 0.75 * clouds_amount);
	float amount = 0.0;
	float d = 0.0;
	if (EYEDIR.y > 0.01) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.18);
		d = texture(clouds, uv * 0.11 + cloud_shift).r * 0.65 + texture(clouds, uv * 0.31 + 0.4 + cloud_shift * 1.6).r * 0.35;
		float cover = mix(0.66, 0.12, clouds_amount);
		amount = smoothstep(cover, cover + 0.27, d) * smoothstep(0.01, 0.22, EYEDIR.y);
	}
	if (night > 0.01) {
		float moon = max(dot(EYEDIR, normalize(moon_direction)), 0.0);
		vec3 glow = vec3(0.75, 0.82, 1.0) * (smoothstep(0.99965, 0.99985, moon) * 1.1 + pow(moon, 900.0) * 0.25 + pow(moon, 30.0) * 0.03);
		vec3 lights = vec3(0.8, 0.88, 1.0) * star_field(EYEDIR) * smoothstep(0.02, 0.25, up);
		if (aurora > 0.01 && EYEDIR.y > 0.05) {
			// Vorhänge aus Licht: mehrere Höhenschichten einer gefalteten Kurve.
			vec3 veil = vec3(0.0);
			// Versatz je Bildpunkt löst die Schichten in weiche Strahlen auf.
			float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
			for (int i = 0; i < 10; i++) {
				float level = (float(i) + jitter) / 10.0;
				float h = 1.0 + level * 0.62;
				vec2 p = EYEDIR.xz / (EYEDIR.y + 0.12) * h * 0.16;
				float fold = texture(clouds, p * 0.55 + vec2(aurora_time * 0.004, 0.0)).r;
				float line = abs(fold - 0.50 + 0.05 * sin(aurora_time * 0.12 + p.x * 3.0));
				float ray = texture(clouds, vec2(p.x * 3.5 + aurora_time * 0.012, 0.3)).r;
				vec3 tone = mix(vec3(0.10, 0.85, 0.42), vec3(0.42, 0.20, 0.75), level);
				veil += tone * smoothstep(0.075, 0.0, line) * (0.25 + ray * 1.2) * (1.0 - level) * (1.0 - level * 0.4);
			}
			lights += veil * 0.24 * aurora * smoothstep(0.05, 0.3, EYEDIR.y);
		}
		color += (glow + lights) * night;
	}
	vec3 lit = mix(cloud_shade, cloud_light, smoothstep(0.9, 0.5, d) * (1.0 - 0.6 * clouds_amount) + pow(sun, 6.0) * 0.4 * day);
	COLOR = mix(color, lit, amount * 0.88);
}
