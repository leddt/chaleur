// Soft masks baked once per track (board_masks.gd): drop shadows of the road
// (R) and of the scenery (B), tight and wide blur, mapped over the world rect
// mask_origin + mask_size. mask_fade eases them in after a bake, per group:
// x = road (drop shadow and apron), y = scenery (dimmed apart while edited).

uniform sampler2D mask_tight_tex : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D mask_wide_tex : hint_default_black, filter_linear, repeat_disable;
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_size = vec2(1.0);
uniform vec2 mask_fade = vec2(0.0);

vec2 mask_uv(vec2 world) {
	return (world - mask_origin) / mask_size;
}

// x = road drop shadow, y = scenery drop shadow (0..1, fade applied).
vec2 mask_shadows(vec2 world) {
	vec2 uv = mask_uv(world);
	vec3 s = mix(texture(mask_tight_tex, uv).rgb, texture(mask_wide_tex, uv).rgb, 0.45);
	return s.rb * mask_fade;
}
