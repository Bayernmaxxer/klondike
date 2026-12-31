shader_type spatial;
render_mode diffuse_burley, cull_back;
// Fels im Stollen: von drei Seiten aufgetragen, feuchte Stellen glänzen, Reif in den Ritzen.

uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 place;
varying vec3 facing;

void vertex() {
	place = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(normalize(facing)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 t = texture(albedo, place.zy * 0.42).rgb * w.x + texture(albedo, place.xz * 0.42).rgb * w.y + texture(albedo, place.xy * 0.42).rgb * w.z;
	t = mix(vec3(dot(t, vec3(0.33))), t, 0.45);
	vec3 big = texture(albedo, place.xz * 0.07 + place.yy * 0.05).rgb;
	float light = dot(t, vec3(0.33));
	float wet = smoothstep(0.30, 0.55, big.g + 0.1 * sin(place.x * 1.7 + place.z));
	float frost = smoothstep(0.55, 0.9, normalize(facing).y) * 0.22;
	ALBEDO = mix(t * mix(0.75, 1.15, big.r) * vec3(0.95, 0.93, 0.92), vec3(0.55, 0.62, 0.70), frost * light * 2.0);
	ROUGHNESS = mix(0.95, 0.45, wet);
	SPECULAR = 0.4;
}
