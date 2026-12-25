// Strands of hot cheese between two slices.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled, depth_draw_always;          // ALPHA: drawn after the ink lines, or there would be nothing but lines

void fragment() {
	vec3 c = mix(vec3(1.0, 0.79, 0.42), vec3(1.0, 0.94, 0.77), UV.x);
	ALBEDO = c * mix(0.74, 1.0, smoothstep(0.0, 0.45, min(UV.y, 1.0 - UV.y)));
	EMISSION = c * 0.05;
	SPECULAR = 0.35;
	ROUGHNESS = 0.40;
	ALPHA = 1.0;
}
