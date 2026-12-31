shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Fernbilder: ein zur Kamera gedrehtes Rechteck pro Baum. Nah an `focus` übernimmt das echte Modell.
uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 focus = vec3(0.0);
uniform float near_radius = 60.0;
uniform float snow = 0.0;

varying float variation;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	variation = fract(origin.x * 0.37 + origin.z * 0.71);
	float scale = length(MODEL_MATRIX[1].xyz);
	vec3 to_camera = CAMERA_POSITION_WORLD - origin;
	to_camera.y = 0.0;
	vec3 forward = normalize(to_camera + vec3(0.001, 0.0, 0.0));
	vec3 right = vec3(forward.z, 0.0, -forward.x);
	float height = INSTANCE_CUSTOM.y;
	float visible = distance(origin, focus) < near_radius ? 0.0 : 1.0;
	vec3 world = origin + (right * VERTEX.x * height * 0.51 + vec3(0.0, VERTEX.y * height * 1.02 - height * 0.01, 0.0)) * scale * visible;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = inverse(mat3(MODEL_MATRIX)) * normalize(forward * 0.6 + right * VERTEX.x + vec3(0.0, 0.8, 0.0));
	UV.x = (UV.x + INSTANCE_CUSTOM.x) / 3.0;
}

void fragment() {
	vec4 t = texture(albedo, UV);
	ALBEDO = t.rgb * (0.78 + 0.44 * variation);
	ALBEDO = mix(ALBEDO, vec3(0.66, 0.70, 0.77), smoothstep(0.32, 0.72, (0.55 * soft_noise(UV * vec2(66.0, 34.0) + variation * 40.0) + 0.45 * soft_noise(UV * vec2(170.0, 96.0) + variation * 90.0))) * 0.72 * snow);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 1.0;
}
