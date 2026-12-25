// The horn panes of a lantern: brightest behind the flame, darker toward the corners.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 colour : source_color = vec3(1.0, 0.66, 0.30);
uniform float glow = 1.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float near = 1.0 - smoothstep(0.02, 0.16, length(at - vec3(0.0, -0.26, 0.0)) - 0.04);
	float breath = 0.94 + 0.06 * sin(TIME * 7.0 + sin(TIME * 2.3) * 3.0);
	ALBEDO = colour * mix(0.45, 1.35, near) * glow * breath;
}
