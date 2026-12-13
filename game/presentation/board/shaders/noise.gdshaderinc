// Shared hash / value noise / fbm for board shaders.

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm_n(vec2 p, int octaves) {
	float v = 0.0;
	float a = 0.5;
	float sum = 0.0;
	vec2 q = p;
	for (int i = 0; i < 6; i++) {
		if (i >= octaves) {
			break;
		}
		v += a * value_noise(q);
		sum += a;
		q = q * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v / max(sum, 0.0001);
}
