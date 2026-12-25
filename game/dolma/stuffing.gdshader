// What is in the leaf: a long little heap of rice and meat that is carried along when the leaf is rolled up
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, skip_vertex_transform;
#include "res://dolma/wrap.gdshaderinc"

uniform sampler2D grains : filter_nearest, repeat_enable;
uniform vec4 share = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec3 col0 : source_color = vec3(0.8, 0.735, 0.6);
uniform vec3 col1 : source_color = vec3(0.56, 0.17, 0.12);
uniform vec3 col2 : source_color = vec3(0.2, 0.36, 0.09);
uniform vec3 col3 : source_color = vec3(0.83, 0.76, 0.64);
uniform vec3 end0 : source_color = vec3(0.90, 0.865, 0.775);          // and done
uniform vec3 end1 : source_color = vec3(0.40, 0.245, 0.15);
uniform vec3 end2 : source_color = vec3(0.18, 0.24, 0.07);
uniform vec3 end3 : source_color = vec3(0.76, 0.62, 0.37);
uniform vec2 dye = vec2(0.0);
uniform float lit = 0.0;

varying flat vec2 off;
varying flat vec4 state;                                              // r rice done, g meat done, b overdone, a sauce

void vertex() {
	float s = INSTANCE_CUSTOM.x;
	float fat = INSTANCE_CUSTOM.y;
	float r = max(fat * 0.05, 0.0002);
	float go = max(clamp(s, 0.0, 1.0) * LONG, FILLS_AT);
	float mine = fract(INSTANCE_CUSTOM.z);
	float lump = 1.0 + 0.14 * sin(VERTEX.x * 9.0 + mine * 30.0) * (1.0 - smoothstep(0.1, 0.5, s));
	float turn = -max(0.0, go - FILLS_AT) / max(r, 0.004);
	vec2 q = vec2(VERTEX.y, VERTEX.z) * r * lump * 0.96;
	q = vec2(q.x * cos(turn) - q.y * sin(turn), q.x * sin(turn) + q.y * cos(turn));
	float flat_ = 1.0 - smoothstep(0.1, 0.4, s);
	q.x = mix(q.x, max(q.x, -r * 0.75), flat_);                       // it lies on the leaf
	vec3 at = vec3(VERTEX.x * (HALF - 0.004 - 0.007 * smoothstep(0.5, 1.0, s)), q.x + r * mix(1.0, 0.75, flat_) + SKIN, q.y - go);
	vec3 n = vec3(NORMAL.x, NORMAL.y * cos(turn) - NORMAL.z * sin(turn), NORMAL.y * sin(turn) + NORMAL.z * cos(turn));
	VERTEX = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(n, 0.0)).xyz);
	off = vec2(mine * 7.0, mine * 3.0);
	state = COLOR;
}

void fragment() {
	vec3 g = texture(grains, UV * vec2(0.42, 0.40) + off).rgb;
	vec3 c = g.g < share.r ? mix(col0, end0, state.r) : g.g < share.r + share.g ? mix(col1, end1, state.g) : g.g < share.r + share.g + share.b ? mix(col2, end2, state.g) : mix(col3, end3, state.g);
	float own = fract(g.g * 31.7);
	c *= mix(0.35, 1.12, g.r);
	c = mix(c, c * vec3(1.02, 0.66, 0.10), clamp(dye.x * (0.55 + 0.9 * own), 0.0, 1.0));
	vec3 red = mix(c * vec3(0.66, 0.20, 0.085) + vec3(0.045, 0.0, 0.0), c * vec3(0.80, 0.36, 0.13) + vec3(0.02, 0.004, 0.0), state.r);      // tomato gets darker and more orange in the pot
	c = mix(c, red, clamp(dye.y * (0.7 + 0.6 * own), 0.0, 1.0));
	ALBEDO = c * (1.0 + 0.35 * lit);
}
