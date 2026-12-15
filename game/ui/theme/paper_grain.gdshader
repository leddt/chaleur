shader_type canvas_item;
render_mode blend_mix;

// Printed-cardboard grain + soft vignette. Put on a full-rect ColorRect on top of
// a screen's background (mouse_filter IGNORE). Grain is static (printed, not
// video) and its cell follows the real pixel size, so it is resolution-independent.

uniform float grain_amount : hint_range(0.0, 0.3) = 0.06;
uniform float vignette_amount : hint_range(0.0, 1.0) = 0.28;
uniform vec3 grain_tint : source_color = vec3(0.93, 0.89, 0.80);

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p + 19.19);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec2 px = floor(SCREEN_UV / SCREEN_PIXEL_SIZE);
	float g = hash(px);
	float d = distance(SCREEN_UV, vec2(0.5));
	float vig = smoothstep(0.45, 1.05, d) * vignette_amount;
	float grain = g * grain_amount;
	vec3 col = mix(vec3(0.0), grain_tint, step(vig, grain));
	COLOR = vec4(col, clamp(grain + vig, 0.0, 1.0));
}
