shader_type canvas_item;
render_mode blend_mix, unshaded;

// Very faint, very soft drifting cloud shade (large smooth blobs only, no fine
// detail) so the printed board still breathes. VERTEX is in world units.

#include "res://presentation/board/shaders/noise.gdshaderinc"

uniform float cloud_amount = 0.075;
uniform float cloud_scale = 0.0032;
uniform float coverage = 0.08;
// World offset of the cloud field, advanced by cloud_layer.gd (not TIME,
// which wraps every hour and would make the field jump).
uniform vec2 drift = vec2(0.0);

varying vec2 v_world;

void vertex() {
	v_world = VERTEX;
}

void fragment() {
	vec2 uv = (v_world + drift) * cloud_scale;
	float fw = max(fwidth(uv.x), fwidth(uv.y));
	float n = b_fbm(uv, 2, fw) * 0.8 + b_noise(uv * 0.45 + 4.0) * 0.35;
	float m = smoothstep(coverage - 0.12, coverage + 0.16, n);
	COLOR = vec4(vec3(0.03, 0.04, 0.07), m * cloud_amount);
}
