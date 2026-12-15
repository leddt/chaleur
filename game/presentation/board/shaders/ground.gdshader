shader_type canvas_item;
render_mode blend_mix, unshaded;

// Board ground: a flat printed colour field (TrackGround preset). Only broad,
// smooth tonal drift; a lighter apron toward the road; baked soft drop
// shadows of the road and scenery; a whisper of paper tooth that fades out
// before it can alias. VERTEX is in world units.

#include "res://presentation/board/shaders/noise.gdshaderinc"
#include "res://presentation/board/shaders/masks.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.16, 0.28, 0.20);
uniform vec3 accent_color : source_color = vec3(0.28, 0.42, 0.30);
uniform vec3 vein_color : source_color = vec3(0.10, 0.18, 0.13);
uniform float contrast = 0.55;
uniform float apron_strength = 0.55;
uniform float shadow_strength = 0.42;
uniform float tooth_amount = 0.012;
uniform sampler2D halo_tex : hint_default_black, filter_linear, repeat_disable;
uniform vec2 focus_center = vec2(0.0);
uniform float focus_radius = 900.0;

varying vec2 v_world;

void vertex() {
	v_world = VERTEX;
}

void fragment() {
	vec2 w = v_world;
	float fw = max(fwidth(w.x), fwidth(w.y));
	// Broad drift (wavelengths ~500-1400 world units): two octaves + one sweep.
	float drift = b_fbm(w / 520.0 + vec2(3.7, 1.1), 2, fw / 520.0);
	float sweep = b_noise(w / 1400.0 + vec2(-2.3, 8.4));
	vec3 col = mix(base_color, accent_color, clamp(0.2 + drift * 0.6 * contrast + sweep * 0.35, 0.0, 1.0));

	// Apron: the board lightens toward the road (printed play area).
	float halo = texture(halo_tex, mask_uv(w)).g * mask_fade.x;
	float apron = smoothstep(0.02, 0.75, halo);
	col = mix(col, mix(base_color, accent_color, 0.62), apron * apron_strength);

	// Far edges fall off gently into the vein colour.
	float d = length(w - focus_center) / max(focus_radius, 1.0);
	col = mix(col, mix(base_color, vein_color, 0.75), smoothstep(0.85, 2.1, d) * (1.0 - apron) * 0.65);

	// Soft drop shadows (road and scenery), cool-tinted multiply.
	vec2 s = mask_shadows(w);
	float shadow = 1.0 - (1.0 - s.x) * (1.0 - s.y);
	col = mix(col, col * vec3(0.48, 0.52, 0.58), shadow * shadow_strength);

	// Paper tooth: one octave, faded out before it reaches pixel size.
	col *= 1.0 + b_fbm(w / 5.0, 1, fw / 5.0) * tooth_amount * 2.0;
	COLOR = vec4(col, 1.0);
}
