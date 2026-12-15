shader_type canvas_item;
render_mode blend_mix, unshaded;

// Printed paint on and around the road (lips, kerbs, lines): vertex colour,
// darkened by the scenery shadows of the baked masks so a tree's shadow runs
// unbroken across asphalt, kerbs and markings.

#include "res://presentation/board/shaders/masks.gdshaderinc"

uniform float shadow_strength = 0.42;

varying vec2 v_world;

void vertex() {
	// World units even when the node is scaled for stroke detail (ink.gd).
	v_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR;
	c.rgb = mix(c.rgb, c.rgb * vec3(0.48, 0.52, 0.58), mask_shadows(v_world).y * shadow_strength);
	COLOR = c;
}
