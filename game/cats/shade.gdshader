// The soft dark spot under a cat: it makes the ground darker where it lies, more in the middle.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

void fragment() {
	float far = length(UV - vec2(0.5)) * 2.0;
	float much = 0.62 * smoothstep(1.0, 0.25, far);
	ALBEDO = vec3(1.0 - much);
}
