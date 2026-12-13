shader_type canvas_item;
render_mode unshaded, blend_mix;

// Spectator seen from above (quad 2x2): wide flat shoulders (instance COLOR)
// and a head set toward the road, shaded close to the shirt's value so rows
// read as people, not eyes. Fades out when smaller than ~2 px, leaving the
// tidy tint strip drawn under each row, so stands never sparkle at fit zoom.
// Calm gentle bob (whole cycles per hour: seamless when TIME wraps).
// INSTANCE_CUSTOM: x = phase, y = head shade (0..1), z = road side (+1 / -1,
// local y).

uniform vec3 hair_dark : source_color = vec3(0.19, 0.15, 0.12);
uniform vec3 hair_light : source_color = vec3(0.36, 0.28, 0.21);

const float PER_HOUR = 6.28318530718 / 3600.0;

varying float v_head;
varying float v_front;

void vertex() {
	v_head = INSTANCE_CUSTOM.y;
	v_front = INSTANCE_CUSTOM.z;
	VERTEX *= 1.0 + 0.035 * sin(TIME * PER_HOUR * 974.0 + INSTANCE_CUSTOM.x);
}

float sdf_aa(float d) {
	float aa = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(-aa, aa, d);
}

void fragment() {
	// QuadMesh UV.y runs opposite to canvas y: flip so p is in local axes.
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float lod = smoothstep(1.6, 3.2, 1.0 / max(fwidth(p.x), 1e-4));
	float shoulders = sdf_aa(length(p / vec2(1.0, 0.55)) - 0.96);
	float head = sdf_aa(length(p - vec2(0.0, 0.3 * v_front)) - 0.30);
	vec3 hair = mix(hair_dark, hair_light, v_head);
	vec3 col = mix(COLOR.rgb, mix(COLOR.rgb * 0.6, hair, 0.5), head);
	COLOR = vec4(col, COLOR.a * max(shoulders, head) * lod);
}
