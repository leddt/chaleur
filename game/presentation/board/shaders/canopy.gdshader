shader_type canvas_item;
render_mode unshaded, blend_mix;

// Tree canopies as one MultiMesh of discs (quad 2x2), drawn in four global
// passes so a clump of overlapping trees reads as one flat vector mass:
//   0 silhouette  every disc grown, dark keyline tone (outline of the union);
//   1 shade       every disc, shade tone;
//   2 light       disc minus its shadow-side crescent, light tone;
//   3 body        disc minus both crescents, body tone.
// A crescent only survives where no other disc covers it with body, i.e. on
// the outer lit / shaded edge of the clump. Colours come from uniforms (live
// TrackStyle edits only touch them); COLOR.r = vegetation a->b mix.
// INSTANCE_CUSTOM: x = tree phase, y = pass, z = sway amplitude (mesh units).

uniform vec3 veg_a : source_color = vec3(0.336, 0.492, 0.374);
uniform vec3 veg_b : source_color = vec3(0.216, 0.357, 0.241);
uniform vec3 light_color : source_color = vec3(0.55, 0.70, 0.52);
uniform vec3 shade_color : source_color = vec3(0.14, 0.24, 0.16);
uniform vec3 keyline_color : source_color = vec3(0.10, 0.17, 0.12);
uniform vec2 light_dir = vec2(-0.55, -0.83);
// Crescent widths, in disc radii.
uniform float light_width = 0.30;
uniform float shade_width = 0.16;

// Sway frequencies are whole cycles per hour: seamless when TIME wraps (3600 s).
const float PER_HOUR = 6.28318530718 / 3600.0;

varying float v_pass;
varying float v_mix;

void vertex() {
	v_pass = INSTANCE_CUSTOM.y;
	v_mix = COLOR.r;
	float dir = TIME * PER_HOUR * 26.0 + 0.55 * sin(TIME * PER_HOUR * 11.0);
	float strength = 0.6 + 0.4 * sin(TIME * PER_HOUR * 401.0 + INSTANCE_CUSTOM.x);
	VERTEX += vec2(cos(dir), sin(dir)) * strength * INSTANCE_CUSTOM.z;
}

float disc(vec2 p) {
	float d = length(p) - 0.985;
	float aa = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(-aa, aa, d);
}

void fragment() {
	// QuadMesh UV.y runs opposite to canvas y: flip so p is in world axes.
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec2 l = normalize(light_dir);
	float cov = disc(p);
	vec3 col = keyline_color;
	if (v_pass > 2.5) {
		cov *= disc(p - l * shade_width) * disc(p + l * light_width);
		col = mix(veg_a, veg_b, v_mix);
	} else if (v_pass > 1.5) {
		cov *= disc(p - l * shade_width);
		col = light_color;
	} else if (v_pass > 0.5) {
		col = shade_color;
	}
	COLOR = vec4(col, cov);
}
