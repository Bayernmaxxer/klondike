shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 focus = vec3(0.0);
uniform float radius = 30.0;
uniform float winter = 0.0;
uniform float tundra = 0.0;

varying float variation;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	variation = fract(sin(dot(floor(origin.xz * 20.0), vec2(12.9898, 78.233))) * 43758.5453);
	float size = 1.0 - smoothstep(radius * 0.6, radius, distance(origin.xz, focus.xz));
	// Im Winter ragen nur einzelne Halme aus dem Schnee.
	size *= mix(1.0, step(0.72, fract(variation * 7.3)), winter);
	// Direkt vor der Kamera würde ein Büschel die ganze Sicht verdecken.
	size *= smoothstep(0.9, 1.9, distance(origin.xz, CAMERA_POSITION_WORLD.xz));
	VERTEX *= size;
	float wind = sin(TIME * 1.6 + origin.x * 0.35 + origin.z * 0.22) * 0.09;
	VERTEX.x += wind * VERTEX.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec4 t = texture(albedo, UV);
	float dry = dot(t.rgb, vec3(0.34, 0.50, 0.16));
	t.rgb = mix(t.rgb, vec3(1.15, 0.92, 0.66) * dry, tundra);
	ALBEDO = t.rgb * mix(mix(vec3(0.50, 0.56, 0.32), vec3(0.75, 0.66, 0.42), variation), vec3(0.80, 0.76, 0.66), winter) * mix(mix(0.35, 0.8, winter), 1.0, 1.0 - UV.y);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
