shader_type spatial;
render_mode diffuse_burley, cull_disabled;
// Fell: Farbe aus den Eckpunkten, feine Strähnen aus einer Stofftextur.

uniform sampler2D strands : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 0.6;
uniform float even = 0.0; // 1: einfarbiges Winterfell

void fragment() {
	float n = texture(strands, UV * vec2(1.6, 4.0)).r / 0.6;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 fur = mix(COLOR.rgb, vec3(0.42), even * smoothstep(0.02, 0.06, COLOR.g));
	ALBEDO = fur * tint * mix(1.0, n, strength) * (1.0 + 0.5 * rim);
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
}
