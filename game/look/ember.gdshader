// The bed of the fire: ash from a scanned fire pit, glowing in its dark cracks, brightest in the middle.
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tile_a : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 fire_light = vec3(1.0);

void fragment() {
	vec3 c = texture(tile_a, UV).rgb;
	float r = length(UV - 0.5) * 2.0;
	float dark = 1.0 - clamp(dot(c, vec3(0.3, 0.59, 0.11)) * 5.0, 0.0, 1.0);
	float beat = 0.8 + 0.2 * sin(TIME * 1.7 + c.r * 90.0);
	float hot = clamp(1.75 - r * 1.7, 0.0, 1.0) * (0.25 + 0.75 * dark) * beat;
	ALBEDO = c * fire_light * (0.34 - 0.14 * r) + vec3(0.62, 0.075, 0.008) * step(0.26, hot) + vec3(0.38, 0.20, 0.012) * step(0.50, hot) + vec3(0.0, 0.32, 0.10) * step(0.80, hot);
	ALPHA = step(r + (dark - 0.5) * 0.25, 0.94);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
