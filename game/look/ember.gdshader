// The bed of the fire: ash from a scanned fire pit, glowing in its dark cracks, brightest in the middle.
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tile_a : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 fire_light = vec3(1.0);

void fragment() {
	vec3 c = texture(tile_a, UV).rgb;
	float r = length(UV - 0.5) * 2.0;
	float dark = 1.0 - clamp(dot(c, vec3(0.3, 0.59, 0.11)) * 3.4, 0.0, 1.0);
	float beat = 0.8 + 0.2 * sin(TIME * 1.7 + c.r * 90.0);
	float hot = clamp(1.5 - r * 1.5, 0.0, 1.0) * dark * beat;
	ALBEDO = c * fire_light * (0.95 - 0.6 * r) + vec3(1.0, 0.22, 0.02) * smoothstep(0.10, 0.42, hot) + vec3(0.7, 0.5, 0.1) * smoothstep(0.5, 0.8, hot);
	ALPHA = step(r + (dark - 0.5) * 0.25, 0.94);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
