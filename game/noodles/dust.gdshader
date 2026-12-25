// A puff of flour: little square crumbs of it fly out flat over the table, slow down and hang in the air for a moment
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform float age = 9.0;               // seconds
uniform float strong = 1.0;
uniform vec3 colour : source_color = vec3(1.0, 0.90, 0.74);
varying float gone;

void vertex() {
	float r = COLOR.a;
	float t = age / (0.55 + 0.75 * r);
	vec3 way = COLOR.rgb * 2.0 - 1.0;
	way.y = abs(way.y) * 0.45;
	vec3 p = way * (0.05 + 0.28 * strong * (1.0 - exp(-age * 5.0)));
	p.y += 0.02 + 0.05 * age - 0.05 * age * age * r;
	float size = mix(0.003, 0.011, r * r) * (0.6 + 0.9 * min(t, 1.0)) * step(t, 1.0);
	gone = t;
	vec4 v = MODELVIEW_MATRIX * vec4(p, 1.0);
	v.xy += UV * size;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = colour * 0.80;
	ALPHA = 0.55 * strong * (1.0 - smoothstep(0.25, 1.0, gone));
}
