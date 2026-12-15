shader_type canvas_item;
render_mode blend_mix, unshaded;

// Burning text (KitFlameText). 6 texture samples per pixel:
//   TEXTURE   glyph rasterized once at screen resolution: R = white fill,
//             A = fill + dark outline (the rim that keeps the text legible);
//   plume_tex low-res "fuel" field baked once on the CPU (FlameBake.plume):
//             1 on the glyph, fading linearly to 0 at the flame height, smeared
//             up-left (lean) and widened as it rises;
//   noise_tex seamless FBM noise, read 3 times (2 for the warp, 1 for tongues).
// Flames = the plume looked up at a noise-displaced position (domain warp,
// stronger near the tips), carved into tongues by an upward-scrolling noise.
// Colours come from Palette (set by KitFlameText).

uniform sampler2D plume_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 color_core : source_color = vec3(1.0, 0.88, 0.55);
uniform vec3 color_mid : source_color = vec3(0.92, 0.65, 0.10);
uniform vec3 color_edge : source_color = vec3(1.0, 0.36, 0.12);
uniform vec3 color_tip : source_color = vec3(0.78, 0.22, 0.16);
// 1 = the glyph itself burns (title); 0 = glyph drawn in glyph_color.
uniform float burn_glyph : hint_range(0.0, 1.0) = 1.0;
uniform vec3 glyph_color : source_color = vec3(1.0);
// 0 = no flames, 1 = full baked height (shorter flames, not just fainter).
uniform float amount : hint_range(0.0, 1.0) = 1.0;
// Time multiplier: 0 = still frame at `phase` (reduced motion).
uniform float motion = 1.0;
uniform float phase = 0.0;
uniform float rise_speed = 0.9;
// Baked flame height (logical px): tongue size and speed scale with it.
uniform float flame_len = 64.0;
// Extra multiplier on the size of the tongues.
uniform float flame_scale = 1.0;
// Horizontal drift of the tongues per unit of height (matches the baked lean).
uniform float lean = 0.35;
// Texture pixels per logical pixel (glyph rendered at screen resolution).
uniform float oversample = 1.0;
// Text box inside the texture (logical px), for the burning glyph gradient.
uniform float text_top = 0.0;
uniform float text_height = 1.0;
uniform vec3 rim_color : source_color = vec3(0.1, 0.05, 0.04);

// Vertex colour = modulate (fragment COLOR already holds the texture alpha,
// which is 0 around the glyph, so it cannot be used to fade the flames).
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float tm = phase + TIME * motion;
	vec2 px = UV / TEXTURE_PIXEL_SIZE / oversample;
	vec2 q = px / (0.73 * flame_len * flame_scale);
	// R = fill coverage (white glyph, premultiplied), A = fill + dark outline.
	vec4 g = texture(TEXTURE, UV);
	float fill = g.r;
	float glyph = g.a;
	float p0 = texture(plume_tex, UV).r;

	// Domain warp, scrolling up. Only above fuel (p0 > 0): nothing leaks
	// below or beside the letters. Always looks downward (flames rise).
	float nx = texture(noise_tex, q * vec2(0.5, 0.3) + vec2(0.0, tm * rise_speed)).r;
	float ny = texture(noise_tex, q * vec2(0.4, 0.25) + vec2(0.43, 0.17 + tm * rise_speed * 0.8)).r;
	float reach = (0.1 + (1.0 - p0)) * smoothstep(0.0, 0.1, p0);
	vec2 warp = vec2(nx - 0.5, abs(ny - 0.5)) * vec2(0.65, 0.35) * flame_len * reach;
	float p = texture(plume_tex, UV + warp * oversample * TEXTURE_PIXEL_SIZE).r;

	// Tongues: tall noise columns, sheared by the lean, rising fast.
	vec2 qt = vec2(q.x + q.y * lean, q.y);
	float tongue = texture(noise_tex, qt * vec2(1.0, 0.45) + vec2(0.61, tm * rise_speed * 1.3)).r;
	tongue = smoothstep(0.15, 0.85, tongue);

	// Height left after `amount` (amount 0.5 = flames half as tall).
	float pe = clamp((p - (1.0 - amount)) / max(amount, 0.001), 0.0, 1.0);
	float body = pe * mix(0.15, 1.7, tongue) - (1.0 - pe) * 0.45;
	float fa = smoothstep(0.08, 0.26, body) * step(0.002, pe);

	float heat = clamp(body * 1.1, 0.0, 1.0);
	vec3 flame = mix(color_tip, color_edge, smoothstep(0.05, 0.4, heat));
	flame = mix(flame, color_mid, smoothstep(0.45, 0.85, heat));

	// Glyph: burning (hot at the base, mustard at the top) or tinted; dark rim.
	float gy = clamp((px.y - text_top) / max(text_height, 1.0), 0.0, 1.0);
	vec3 burn = mix(color_mid, color_core, smoothstep(0.15, 0.95, gy) * (0.8 + 0.2 * tongue));
	vec3 gcol = mix(glyph_color, burn, burn_glyph);
	float rim = max(glyph - fill, 0.0);
	vec3 glyph_col = (gcol * fill + rim_color * rim) / max(glyph, 0.0001);

	// Glyph over flames (straight alpha).
	float a = glyph + fa * (1.0 - glyph);
	vec3 col = (glyph_col * glyph + flame * fa * (1.0 - glyph)) / max(a, 0.0001);
	COLOR = vec4(col * tint.rgb, a * tint.a);
}
