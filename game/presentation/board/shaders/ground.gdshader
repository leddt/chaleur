shader_type canvas_item;
render_mode blend_mix, unshaded;

// Procedural board ground (grass / dirt / sand / snow / rock) in world space.
// Drawn on a large world rectangle under the road; VERTEX is in world units.

#include "res://presentation/board/shaders/noise.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.16, 0.28, 0.20);
uniform vec3 accent_color : source_color = vec3(0.28, 0.42, 0.30);
uniform vec3 vein_color : source_color = vec3(0.10, 0.18, 0.13);
uniform float pattern_scale = 14.0;
uniform float contrast = 0.55;
uniform float vein_strength = 0.38;
uniform float grit_amount = 0.18;
// Track centre and radius: the board darkens softly away from the track.
uniform vec2 focus_center = vec2(0.0);
uniform float focus_radius = 900.0;

varying vec2 v_world;

void vertex() {
	v_world = VERTEX;
}

void fragment() {
	vec2 px = v_world / max(pattern_scale, 0.001);
	float n = fbm_n(px * 0.55, 4);
	float detail = fbm_n(px * 1.7 + 19.7, 4);
	float veins = abs(fbm_n(px * 0.35 + 7.3, 4) - 0.5) * 2.0;
	veins = smoothstep(0.35, 0.85, veins);
	float blend = mix(0.5, mix(n, detail, 0.35), contrast);
	vec3 col = mix(base_color, accent_color, clamp(blend, 0.0, 1.0));
	col = mix(col, vein_color, veins * vein_strength);
	// Mottled light patches at a larger scale give the board some depth.
	float patches = fbm_n(v_world * 0.0035 + 3.1, 3);
	col *= mix(0.88, 1.1, patches);
	float grit = step(0.92, hash21(floor(v_world * 0.5)));
	col = mix(col, vein_color, grit * grit_amount);
	float d = length(v_world - focus_center) / max(focus_radius, 1.0);
	col *= mix(1.0, 0.55, smoothstep(0.9, 2.2, d));
	COLOR = vec4(col, 1.0);
}
