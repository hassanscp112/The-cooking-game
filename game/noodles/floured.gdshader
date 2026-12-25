// Dry flour on the wood where somebody pulls noodles: thick in the middle, thin and streaky towards its edge
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform float much = 0.0;
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float g = texture(grit, at * 2.3).b;
	float fine = texture(grit, at * vec2(9.0, 23.0)).b;
	float r = length(p * vec2(1.0, 1.0)) + (g - 0.5) * 0.55;
	float in_it = 1.0 - smoothstep(0.30, 0.86, r);
	ALBEDO = vec3(0.78, 0.71, 0.58);
	ALPHA = much * in_it * smoothstep(0.62 - 0.50 * in_it, 0.84 - 0.30 * in_it, fine * 0.55 + g * 0.55) * 0.85;
}
