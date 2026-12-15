shader_type canvas_item;
render_mode blend_mix, unshaded;

// Flat printed asphalt. The TrackStyle grain colours become the two ends of a
// very slow, smooth tonal drift (no pixel grain). Scenery shadows that reach
// the road (a tree leaning over it) darken it like the ground.

#include "res://presentation/board/shaders/noise.gdshaderinc"
#include "res://presentation/board/shaders/masks.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.28, 0.29, 0.31);
uniform vec3 dark_color : source_color = vec3(0.24, 0.25, 0.26);
uniform vec3 light_color : source_color = vec3(0.31, 0.32, 0.34);
uniform float drift_amount = 0.55;
uniform float tooth_amount = 0.010;
uniform float shadow_strength = 0.42;

varying vec2 v_world;

void vertex() {
	// World units even when the node is scaled for stroke detail (ink.gd).
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 w = v_world;
	float fw = max(fwidth(w.x), fwidth(w.y));
	float n = b_fbm(w / 220.0 + vec2(1.3, 7.9), 2, fw / 220.0);
	// Drift around the picked asphalt colour (its mean stays on the swatch).
	vec3 tone = mix(dark_color, light_color, smoothstep(-0.35, 0.35, n)) - 0.5 * (dark_color + light_color);
	vec3 col = base_color + tone * drift_amount;
	col *= 1.0 + b_fbm(w / 4.0, 1, fw / 4.0) * tooth_amount * 2.0;
	col = mix(col, col * vec3(0.48, 0.52, 0.58), mask_shadows(w).y * shadow_strength);
	COLOR = vec4(col, COLOR.a);
}
