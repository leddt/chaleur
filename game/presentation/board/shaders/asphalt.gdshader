shader_type canvas_item;
render_mode blend_mix, unshaded;

// Pixel grain on the asphalt band, in world space (VERTEX = world units),
// plus faint tyre-worn streaks along the racing lane.

#include "res://presentation/board/shaders/noise.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.28, 0.29, 0.31);
uniform vec3 dark_color : source_color = vec3(0.24, 0.25, 0.26);
uniform vec3 light_color : source_color = vec3(0.31, 0.32, 0.34);
uniform float grain_world = 1.15;

varying vec2 v_world;

void vertex() {
	v_world = VERTEX;
}

void fragment() {
	float h = hash21(floor(v_world / max(grain_world, 0.001)));
	vec3 col = base_color;
	if (h > 0.78) {
		col = dark_color;
	} else if (h > 0.70) {
		col = light_color;
	}
	// Large soft stains so the road does not look flat.
	float stain = fbm_n(v_world * 0.02, 3);
	col *= mix(0.93, 1.06, stain);
	COLOR = vec4(col, COLOR.a);
}
