// Band-limited noise for the board shaders (flat printed look: no pixel grain).
// Gradient noise with a quintic fade: zero mean and C2-smooth, so an octave
// can be faded out as it approaches the pixel size without shifting the mean.
// `fw` arguments are the screen footprint of one pixel in the noise's units.

vec2 b_hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy) * 2.0 - 1.0;
}

// Roughly in [-0.7, 0.7], mean 0.
float b_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(b_hash22(i), f);
	float b = dot(b_hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(b_hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(b_hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Weight of a feature of period 1 seen with a pixel footprint `fw`:
// 1 while a period spans >= ~4 px, 0 below ~2 px.
float b_lod(float fw) {
	return 1.0 - smoothstep(0.25, 0.5, fw);
}

// 1-3 octaves, each faded out before it reaches the pixel size (no shimmer,
// no blocks at any zoom). Roughly in [-0.6, 0.6], mean 0.
float b_fbm(vec2 p, int octaves, float fw) {
	float v = 0.0;
	float a = 0.5;
	float f = 1.0;
	for (int i = 0; i < 3; i++) {
		if (i >= octaves) {
			break;
		}
		v += a * b_lod(fw * f) * b_noise(p * f + vec2(float(i) * 17.31, float(i) * -9.17));
		f *= 2.03;
		a *= 0.5;
	}
	return v * 1.4;
}
