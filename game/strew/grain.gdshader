// Grains in the air and where they lie: salt, sugar, leaves. Drawn after the ink, they are too small for a line around them.
shader_type spatial;
render_mode cull_back, specular_disabled, depth_draw_always, shadows_disabled;

varying vec3 tint;

void vertex() {
	tint = COLOR.rgb * COLOR.rgb * (0.6 + 0.4 * COLOR.rgb);
}

void fragment() {
	ALBEDO = tint;
	EMISSION = tint * 0.16;
	ALPHA = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0) / PI;
}
