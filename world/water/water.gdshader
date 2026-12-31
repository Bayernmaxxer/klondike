shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform sampler2D waves : hint_normal, filter_linear_mipmap, repeat_enable;

uniform float winter = 0.0;

varying vec2 flow_uv;

void vertex() {
	flow_uv = UV;
}

void fragment() {
	float depth = COLOR.r;
	// Zwei Schichten laufen versetzt mit, damit die Strömung nicht springt.
	vec2 a = vec2(flow_uv.x * 0.16, flow_uv.y * 0.11 - TIME * 0.11);
	vec2 b = vec2(flow_uv.x * 0.09 + 0.37, flow_uv.y * 0.07 - TIME * 0.066);
	vec3 n = texture(waves, a).xyz + texture(waves, b).xyz - 1.0;
	vec3 view_up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 view_x = normalize((VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 view_z = normalize((VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	NORMAL = normalize(view_up + (view_x * n.x + view_z * n.y) * 0.22);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float foam = smoothstep(0.62, 0.95, n.x * 0.5 + n.y * 0.5 + 0.35) * smoothstep(0.35, 0.05, depth) * 0.35;
	ALBEDO = mix(vec3(0.075, 0.085, 0.06), vec3(0.03, 0.055, 0.05), depth) + foam;
	ALPHA = clamp(mix(0.25, 0.86, smoothstep(0.0, 0.65, depth)) + fresnel * 0.5 + foam, 0.0, 0.96) * smoothstep(0.92, 1.0, COLOR.g);
	// Randeis im Winter, mit unregelmäßiger Kante.
	float ice = smoothstep(0.42, 0.30, depth + texture(waves, flow_uv * 0.13).x * 0.35 - 0.12) * winter;
	ALBEDO = mix(ALBEDO, vec3(0.50, 0.58, 0.66), ice);
	ALPHA = mix(ALPHA, 0.93 * smoothstep(0.92, 1.0, COLOR.g), ice);
	NORMAL = normalize(mix(NORMAL, view_up, ice));
	ROUGHNESS = mix(0.08, 0.38, ice);
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
