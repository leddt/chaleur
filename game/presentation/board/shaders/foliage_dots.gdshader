shader_type canvas_item;
render_mode unshaded, blend_mix;

// MultiMesh tree canopy blobs swaying in a slow global wind.
// INSTANCE_CUSTOM x = phase, z = amplitude (mesh units).

varying float v_phase;

void vertex() {
	v_phase = INSTANCE_CUSTOM.x;
	float amp = INSTANCE_CUSTOM.z;
	float dir = TIME * 0.045 + 0.55 * sin(TIME * 0.019) + 0.22 * sin(TIME * 0.007);
	float strength = 1.05 + 1.15 * (0.5 + 0.5 * sin(TIME * 0.13 + 0.4 * sin(TIME * 0.031)));
	vec2 wind = vec2(cos(dir), sin(dir)) * strength;
	vec2 perp = vec2(-wind.y, wind.x);
	float local_amp = 0.78 + 0.22 * sin(v_phase);
	float flutter = sin(TIME * 2.4 + v_phase * 3.1);
	VERTEX += (wind * local_amp + perp * (0.16 * flutter)) * amp;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Soft inner shading: blobs read as rounded canopies.
	float r = length(p);
	COLOR.rgb *= mix(1.08, 0.86, smoothstep(0.2, 1.0, length(p + vec2(0.35, 0.35))));
	COLOR.a *= 1.0 - smoothstep(0.82, 1.0, r);
}
