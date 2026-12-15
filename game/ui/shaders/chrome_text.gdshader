shader_type canvas_item;
render_mode blend_mix, unshaded;

// Soft embossed chrome for display text (v2 port of the v1 tagline effect).
// TEXTURE is the white-on-transparent glyph raster (KitChromeText); only its
// alpha is used. A slow specular sweep crosses the letters unless motion = 0.

uniform vec3 metal_dark : source_color = vec3(0.34, 0.36, 0.40);
uniform vec3 metal_mid : source_color = vec3(0.62, 0.64, 0.68);
uniform vec3 metal_light : source_color = vec3(0.90, 0.91, 0.93);
uniform vec3 env_tint : source_color = vec3(0.42, 0.55, 0.66);
uniform float sweep_speed = 0.35;
uniform float band_density = 9.0;
uniform float gloss = 0.52;
uniform float emboss_px = 2.0; // emboss sample distance, in texture pixels
uniform float emboss_strength = 0.55;
uniform float motion = 1.0; // 0 = still frame (reduced motion)
uniform float phase = 0.0;

void fragment() {
	float a = texture(TEXTURE, UV).a;
	if (a < 0.01) {
		discard;
	}
	float t = phase + TIME * motion;

	// Soft horizontal metal bands, close to mid grey.
	float band = sin((UV.y * band_density + UV.x * 1.2) * 3.14159) * 0.5 + 0.5;
	float band2 = sin((UV.y * band_density * 2.6 - UV.x * 0.8) * 3.14159) * 0.5 + 0.5;
	band = mix(0.5, mix(band, band2, 0.35), 0.62);
	vec3 col = mix(metal_dark, metal_mid, band);
	col = mix(col, metal_light, band * band * 0.42);

	// Specular sweep travelling left to right, plus a sky-tinted rim.
	float sweep = UV.x * 1.2 + UV.y * 0.25 - t * sweep_speed;
	float spec = pow(max(0.0, sin(sweep * 6.28318)), mix(8.0, 28.0, gloss));
	float rim = pow(1.0 - abs(UV.y - 0.5) * 2.0, 1.6);
	col = mix(col, metal_light, spec * gloss * 0.6);
	col = mix(col, env_tint, rim * 0.2 + spec * 0.1);
	col += metal_light * smoothstep(0.62, 0.12, UV.y) * 0.14;

	// Emboss from the glyph alpha (light from the top-left).
	vec2 px = TEXTURE_PIXEL_SIZE * emboss_px;
	float a_l = texture(TEXTURE, UV + vec2(-px.x, 0.0)).a;
	float a_r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
	float a_u = texture(TEXTURE, UV + vec2(0.0, -px.y)).a;
	float a_d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	float a_tl = texture(TEXTURE, UV - px).a;
	float a_br = texture(TEXTURE, UV + px).a;
	float gx = (a_r - a_l) + (a_br - a_tl) * 0.55;
	float gy = (a_d - a_u) + (a_br - a_tl) * 0.55;
	float ndotl = clamp((-0.55 * gx - 0.85 * gy) * 1.9, -1.0, 1.0);
	float highlight = smoothstep(0.08, 0.7, ndotl);
	float shadow = smoothstep(0.08, 0.7, -ndotl);
	col = mix(col, metal_light, highlight * emboss_strength * 0.65);
	col = mix(col, metal_dark, shadow * emboss_strength * 0.55);
	float edge = smoothstep(0.18, 0.55, a) * (1.0 - smoothstep(0.55, 0.92, a));
	col += metal_light * highlight * edge * 0.2 * emboss_strength;
	col -= vec3(0.08) * shadow * edge * emboss_strength;

	COLOR = vec4(col, a * COLOR.a);
}
