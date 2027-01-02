shader_type spatial;
// Leichter Soldat für ganze Kolonnen. Der Gleichschritt entsteht hier, Farben stehen an den Punkten:
// Grau wird zur Jacke, Blau zur Hose.
// INSTANCE_CUSTOM: x = Eigenart, y = Gehen (0 bis 1), z = Takt (0 bis 1)

uniform vec3 coat : source_color = vec3(0.7, 0.19, 0.12);
uniform vec3 trousers : source_color = vec3(0.17, 0.21, 0.31);

const float HIP = 0.93;
const float KNEE = 0.50;

varying vec3 up;
varying float own;

// Dreht einen Punkt um eine Querachse in Höhe `high`. Positiv = nach vorn.
vec3 swing(vec3 point, float high, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec2 rel = vec2(point.y - high, point.z);
	return vec3(point.x, high + rel.x * c + rel.y * s, rel.y * c - rel.x * s);
}

void vertex() {
	own = INSTANCE_CUSTOM.x;
	float walk = INSTANCE_CUSTOM.y;
	float beat = INSTANCE_CUSTOM.z * TAU;
	vec3 at = VERTEX;
	vec3 n = NORMAL;
	float side = smoothstep(-0.06, 0.06, at.x);
	float leg = mix(sin(beat + PI), sin(beat), side) * 0.44 * walk;
	// Nur das vorschwingende Bein beugt das Knie.
	float bend = mix(max(0.0, cos(beat + PI)), max(0.0, cos(beat)), side) * 0.68 * walk;
	float low = 1.0 - smoothstep(HIP - 0.10, HIP + 0.04, at.y);
	bool is_arm = abs(at.x) > 0.19 && at.y > 0.66 && at.y < 1.40;
	if (low > 0.0 && !is_arm) {
		if (at.y < KNEE + 0.04) {
			float knee = -bend * (1.0 - smoothstep(KNEE - 0.06, KNEE + 0.04, at.y));
			at = swing(at, KNEE, knee);
			n = swing(n, 0.0, knee);
		}
		at = swing(at, HIP, leg * low);
		n = swing(n, 0.0, leg * low);
	}
	// Die linke Hand schwingt mit, die rechte trägt das Gewehr.
	if (is_arm && at.x > 0.0) {
		float arm = -sin(beat) * 0.42 * walk * (1.0 - smoothstep(1.20, 1.40, at.y));
		at = swing(at, 1.38, arm);
		n = swing(n, 0.0, arm);
	}
	at.y -= 0.035 * abs(sin(beat)) * walk;
	// Wer steht, atmet und verlagert sein Gewicht.
	float rest = (1.0 - walk) * smoothstep(0.2, 1.6, at.y);
	at.x += rest * 0.016 * sin(TIME * (0.5 + 0.3 * own) + own * 40.0);
	at.z += rest * 0.008 * sin(TIME * (1.3 + 0.4 * own) + own * 17.0);
	at *= 0.96 + 0.07 * fract(own * 5.7);
	VERTEX = at;
	NORMAL = n;
	up = (MODEL_MATRIX * vec4(n, 0.0)).xyz;
}

void fragment() {
	float gray = step(abs(COLOR.r - COLOR.g) + abs(COLOR.g - COLOR.b), 0.03) * step(0.4, COLOR.r);
	float blue = step(0.5, COLOR.b - COLOR.r);
	vec3 color = mix(mix(COLOR.rgb, coat * 0.68, gray), trousers * 0.7, blue);
	color *= 0.86 + 0.28 * fract(own * 7.31);
	color = mix(color, vec3(0.62, 0.66, 0.72), smoothstep(0.8, 0.99, normalize(up).y) * 0.35);
	ALBEDO = color;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
