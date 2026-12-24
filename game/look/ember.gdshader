// The bed of the fire: ash from a scanned fire pit, glowing in its dark cracks, brightest in the middle.
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tile_a : source_color, filter_nearest_mipmap, repeat_disable;

void fragment() {
	vec3 c = texture(tile_a, UV).rgb;
	float r = length(UV - 0.5) * 2.0;
	float dark = 1.0 - smoothstep(0.15, 0.31, dot(c, vec3(0.3, 0.59, 0.11)));      // the coals are the dark spots, the pale ones are ash
	float beat = 0.86 + 0.14 * sin(TIME * 1.7 + c.r * 90.0);
	float hot = clamp(1.55 - r * 1.35, 0.0, 1.0) * (0.12 + 0.88 * dark) * beat;
	vec3 glow = mix(vec3(0.42, 0.05, 0.02), vec3(0.88, 0.26, 0.04), step(0.44, hot));
	glow = mix(glow, vec3(1.0, 0.62, 0.16), step(0.66, hot));
	ALBEDO = mix(c * vec3(1.0, 0.80, 0.62) * (1.05 - 0.45 * r), glow, step(0.27, hot));
	ALPHA = step(r + (dark - 0.5) * 0.25, 0.94);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
