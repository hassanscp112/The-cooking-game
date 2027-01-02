// The grains that boiling water throws about over a heap of them (Swarm.dance). Where each one is stands in the water's moving picture like
// in swarm.gdshader, but they are lit and coloured like the heap under them: with the light of a soup they were orange on white rice.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_back, shadows_disabled, depth_draw_always;      // after the ink, or each was all outline
uniform sampler2D dye : filter_nearest, repeat_disable;
uniform float wide = 0.1;
uniform float flare = 0.0;
uniform float grains = 520.0;
uniform float roll = 0.0;
uniform float up = 1.0;
uniform vec3 grain = vec3(0.7);          // linear
uniform vec3 half_ = vec3(0.0055, 0.0018, 0.002);
uniform float soft = 0.0;
uniform float bed = 0.0;                 // metres the heap stands over the water
#include "res://liquid/high.gdshaderinc"
varying flat float own;
varying float top_;

float chance(float a) {
	return fract(sin(a * 91.3458) * 4753.5453);
}

void vertex() {
	vec4 me = INSTANCE_CUSTOM;
	vec4 k = textureLod(dye, me.xy, 0.0);
	float number = me.w / grains;
	float c1 = chance(number + 0.13);
	float c2 = chance(number + 0.57);
	float c3 = chance(number + 0.91);
	vec2 p = vec2(k.r * 255.0 * 256.0 + k.g * 255.0, k.b * 255.0 * 256.0 + k.a * 255.0) / 65535.0 * 2.0 - 1.0;
	float f = fract(roll * (0.6 + 0.8 * c1) + c2 * 7.0);
	float there = smoothstep(0.0, 0.14, f) * (1.0 - smoothstep(0.66, 0.97, f)) * smoothstep(c3 * 0.9, c3 * 0.9 + 0.1, up);
	float a = c3 * 40.0 + roll * (c1 - 0.5) * 16.0 + turn * 0.02;
	float lean = sin(roll * (3.0 + 5.0 * c2) + c1 * 6.28) * 0.9;            // head over heels
	vec3 along = normalize(vec3(cos(a), lean, sin(a)));
	vec3 side = normalize(vec3(-sin(a), (c1 - 0.5) * 0.7, cos(a)));
	vec3 high_ = normalize(cross(side, along));
	side = cross(along, high_);
	mat3 m = mat3(along, high_, side);
	vec3 s = half_ * (0.90 + 0.25 * c2);
	float h = min(high(p), mix(0.5, lip, smoothstep(0.55, 0.93, length(p))));
	p *= 1.0 + clamp(h, -0.4, 0.4) * flare;
	vec3 q = m * (VERTEX * s);
	top_ = dot(m * VERTEX, vec3(0.0, 1.0, 0.0)) * 0.5 + 0.5;
	NORMAL = m * normalize(NORMAL / s);
	VERTEX = there > 0.02 ? vec3(p.x, h, p.y) + (q + vec3(0.0, bed + mix(-2.4, 0.9 * c1, there) * s.y, 0.0)) / wide : vec3(0.0, -0.2, 0.0);
	own = chance(number + 0.33);
}

void fragment() {
	vec3 c = mix(grain, vec3(0.86, 0.90, 0.88), 0.58) * mix(0.88, 1.06, own);      // wet and full of light, paler than those that lie still
	float edge = smoothstep(0.05, 0.55, dot(normalize(NORMAL), normalize(VIEW)));
	c *= mix(0.62, 1.0, edge) * mix(0.72, 1.06, top_);
	ALBEDO = c;
	SPECULAR = 0.45;
	ROUGHNESS = 0.34;
	ALPHA = 1.0;
}
