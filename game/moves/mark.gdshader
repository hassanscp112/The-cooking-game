shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// a line drawn with chalk: it has gaps where the ground is rough
uniform vec4 colour : source_color = vec4(1.0);

float rnd(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float r = rnd(UV * 90.0) * 0.6 + rnd(UV * 40.0 + 7.0) * 0.4;
	ALBEDO = colour.rgb * (0.75 + 0.25 * r);
	ALPHA = colour.a * step(0.24, r);
}
