shader_type canvas_item;
render_mode blend_mix, unshaded;

// Two drifting layers of cloud shadows in world space (VERTEX = world units).

#include "res://presentation/board/shaders/noise.gdshaderinc"

uniform float cloud_amount = 0.2;
uniform float cloud_scale = 0.0048;
uniform float cloud_coverage = 0.58;
uniform float cloud_contrast = 0.72;
uniform float cloud_detail = 0.65;
uniform float cloud_speed_near = 26.0;
uniform float cloud_speed_far = 9.5;
uniform float cloud_near_weight = 0.55;
uniform vec2 cloud_wind_near = vec2(1.0, 0.32);
uniform vec2 cloud_wind_far = vec2(0.55, -0.75);

varying vec2 v_world;

float cloud_field(vec2 uv, float detail) {
	vec2 w1 = vec2(fbm_n(uv * 0.9 + vec2(0.0, 3.1), 3), fbm_n(uv * 0.9 + vec2(4.2, 1.0), 3));
	vec2 warped = uv + (w1 - 0.5) * (0.7 + detail * 0.55);
	float body = fbm_n(warped, 4);
	vec2 w2 = vec2(fbm_n(warped * 2.4 + vec2(8.1, -2.3), 4), fbm_n(warped * 2.4 + vec2(-3.4, 6.7), 4));
	float rim = fbm_n(warped * 1.15 + (w2 - 0.5) * (0.9 * detail), 5);
	float fine = fbm_n(warped * (3.2 + detail * 2.0) + 17.0, 4);
	return mix(mix(body, rim, 0.42), fine, 0.18 * detail);
}

float layer_mask(float clouds, float coverage, float contrast, float detail) {
	clouds = mix(0.5, clouds, contrast);
	float edge = mix(0.16, 0.05, contrast) * mix(1.15, 0.75, detail);
	float mask = smoothstep(coverage - edge, coverage + edge * 1.25, clouds);
	return mask * mask * (3.0 - 2.0 * mask);
}

void vertex() {
	v_world = VERTEX;
}

void fragment() {
	vec2 far_uv = (v_world + cloud_wind_far * (TIME * cloud_speed_far)) * (cloud_scale * 0.92);
	vec2 near_uv = (v_world + cloud_wind_near * (TIME * cloud_speed_near)) * (cloud_scale * 1.35)
			+ vec2(31.7, -19.3);
	float far_m = layer_mask(cloud_field(far_uv, cloud_detail * 0.85), cloud_coverage - 0.04,
			cloud_contrast * 0.9, cloud_detail);
	float near_m = layer_mask(cloud_field(near_uv, cloud_detail), cloud_coverage + 0.03,
			cloud_contrast, cloud_detail);
	float mask = clamp(far_m * (1.0 - cloud_near_weight * 0.35) + near_m * cloud_near_weight, 0.0, 1.0);
	COLOR = vec4(vec3(0.02, 0.03, 0.05), mask * cloud_amount);
}
