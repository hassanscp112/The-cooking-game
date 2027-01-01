// The fire on anything that has no browning of its own: a walnut, a handful of corn, an olive. It lies over its own paint and darkens it in specks,
// first where it sticks out. See Nature.tan().
shader_type spatial;
render_mode blend_mul, unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform float brown = 0.0;              // as in Browning: 0 raw, 0.35 golden, 0.6 brown, 0.85 dark, 1 burnt
uniform float boiled = 0.0;             // dull and dark from hot water or from its own steam
uniform vec3 boiled_is = vec3(0.80, 0.74, 0.60);
varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * 0.00012;
}

void fragment() {
	vec3 w = at * 900.0;
	float speck = fract(sin(dot(floor(at * 1100.0), vec3(12.99, 78.23, 37.72))) * 43758.55);
	float blotch = 0.5 + 0.5 * sin(w.x * 0.41 + 1.3 * sin(w.z * 0.33)) * sin(w.y * 0.37 + w.z * 0.29);
	float b = brown * (0.72 + 0.42 * blotch + 0.16 * (speck - 0.5));
	vec3 c = mix(vec3(1.0), vec3(1.0, 0.82, 0.55), smoothstep(0.05, 0.35, b));
	c = mix(c, vec3(0.66, 0.42, 0.24), smoothstep(0.28, 0.60, b));
	c = mix(c, vec3(0.30, 0.18, 0.12), smoothstep(0.60, 0.90, b));
	c = mix(c, vec3(0.08, 0.07, 0.065), smoothstep(0.85, 1.08, b));
	ALBEDO = c * mix(vec3(1.0), boiled_is, boiled * (0.85 + 0.15 * blotch));
}
