// A puff of flour: fine crumbs of it fly out flat over the table, slow down and hang in the air for a moment, with a soft haze between them
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform float age = 9.0;               // seconds
uniform float strong = 1.0;
uniform vec3 colour : source_color = vec3(1.0, 0.90, 0.74);
varying float gone;
varying float haze;
varying vec2 at;

void vertex() {
	float r = COLOR.a;
	haze = UV2.x;
	float t = age / (0.55 + 0.75 * r + 0.3 * haze);
	vec3 way = COLOR.rgb * 2.0 - 1.0;
	way.y = abs(way.y) * 0.45;
	vec3 p = way * (0.05 + mix(0.30, 0.17, haze) * strong * (1.0 - exp(-age * 5.0)));
	p.y += 0.02 + 0.05 * age - 0.05 * age * age * r * (1.0 - haze);
	float size = mix(mix(0.0014, 0.0036, r * r), 0.05 + 0.05 * r + 0.07 * min(t, 1.0), haze) * step(t, 1.0);
	gone = t;
	at = UV;
	vec4 v = MODELVIEW_MATRIX * vec4(p, 1.0);
	v.xy += UV * size;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(at);
	float soft = 1.0 - smoothstep(0.0, 1.0, r);
	ALBEDO = mix(colour * 0.80, vec3(0.72, 0.52, 0.32), haze);
	ALPHA = strong * (1.0 - smoothstep(0.25, 1.0, gone)) * mix(0.75 * step(r, 1.0), 0.17 * soft * soft, haze);
}
