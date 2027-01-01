shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// a line drawn with chalk: it has gaps where the ground is rough. The shadow in it has none
uniform vec4 colour : source_color = vec4(1.0);
uniform float over = 0.09;
uniform float rough = 1.0;

float rnd(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);           // over whatever leaves and pebbles lie there, not through feet and legs
	POSITION = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - over / length(v.xyz)), 1.0);
}

void fragment() {
	float r = rnd(UV * 90.0) * 0.6 + rnd(UV * 40.0 + 7.0) * 0.4;
	ALBEDO = colour.rgb * mix(1.0, 0.75 + 0.25 * r, rough);
	ALPHA = colour.a * mix(1.0, step(0.24, r), rough);
}
