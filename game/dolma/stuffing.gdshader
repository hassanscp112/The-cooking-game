// What is in the leaf: a long little heap of rice and meat that is carried along when the leaf is rolled up
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, skip_vertex_transform;
#include "res://dolma/wrap.gdshaderinc"
#include "res://dolma/stuffing.gdshaderinc"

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
	float in_ = smoothstep(0.35, 0.75, s);
	vec2 q = vec2(VERTEX.y, VERTEX.z) * r * lump * 0.96 * mix(1.0, ends(abs(VERTEX.x), step(1.99, INSTANCE_CUSTOM.z)).x, in_);
	q = vec2(q.x * cos(turn) - q.y * sin(turn), q.x * sin(turn) + q.y * cos(turn));
	float flat_ = 1.0 - smoothstep(0.1, 0.4, s);
	q.x = mix(q.x, max(q.x, -r * 0.75), flat_);                       // it lies on the leaf
	vec3 at = vec3(VERTEX.x * (HALF - 0.003 - 0.003 * in_), q.x + r * mix(1.0, 0.75, flat_) + SKIN, q.y - go);
	vec3 n = vec3(NORMAL.x, NORMAL.y * cos(turn) - NORMAL.z * sin(turn), NORMAL.y * sin(turn) + NORMAL.z * cos(turn));
	VERTEX = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(n, 0.0)).xyz);
	off = vec2(mine * 7.0, mine * 3.0);
	state = COLOR;
}

void fragment() {
	vec3 c = stuffed(UV * vec2(0.42, 0.40) + off, state);
	ALBEDO = c * (1.0 + 0.35 * lit);
}
