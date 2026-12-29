// The outline of something that isn't there yet, like chalk on glass.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform float want = 0.0;     // 1: somebody has what is missing in their arms
uniform float strong = 1.0;   // how well one sees it

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float beat = 0.5 + 0.5 * sin(TIME * mix(2.2, 6.0, step(0.5, want)));
	ALBEDO = vec3(0.90, 0.93, 0.92);
	ALPHA = clamp(strong * (0.13 + 0.62 * rim * rim + 0.05 * beat + want * (0.10 + 0.16 * beat)), 0.0, 0.9);
}
