// The dark edge round a piece where it goes into the soup. Without it the pieces seem to lie on top.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled;
varying vec2 p;
void vertex() { p = VERTEX.xz; }
void fragment() {
	float d = 1.0 - smoothstep(0.50, 1.0, length(p));
	ALBEDO = mix(vec3(1.0), vec3(0.50, 0.38, 0.30), d * COLOR.a);
}
