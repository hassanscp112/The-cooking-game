// The flour in the hollow of the big trough. Its middle is as high as the loose flour that a scoop takes, see grains/; towards the
// walls it goes over softly into flour that only lies there.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
#include "res://dough/dough.gdshaderinc"

uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform float field = 0.33;
uniform float aimed = 0.0;
uniform vec2 half = vec2(0.15, 0.283);
const float PIT = 0.112;                 // so wide the live flour is
const float LEVEL = 0.150;               // and so high the rest lies

varying vec2 at;
varying float slope;                    // the side towards the fire is lighter, whatever light falls on it: else one sees no heap

float still(vec2 p) {                    // hand-high waves, higher towards the two ends
	return LEVEL + 0.030 * smoothstep(0.13, 0.25, abs(p.y)) * (0.75 + 0.25 * sin(p.x * 19.0 + 2.0)) + 0.022 * smoothstep(0.05, 0.15, p.x) + 0.007 * sin(p.y * 31.0 + 1.7 * sin(p.x * 24.0)) + 0.004 * sin(p.x * 47.0 + p.y * 19.0 + 1.0)
			- 0.010 * smoothstep(0.0, 0.03, abs(p.x) - half.x + 0.03) * 0.6;
}

float top(vec2 p) {
	float r = length(p);
	vec2 q = r > PIT ? p * (PIT / r) : p;
	float live = textureLod(heights, q / field + 0.5, 0.0).r - max(r - PIT, 0.0) * 0.55;
	return mix(live, still(p), smoothstep(PIT, PIT + 0.052, r + 0.006 * sin(atan(p.y, p.x) * 5.0)));
}

void vertex() {
	vec2 p = VERTEX.xz;
	at = p;
	const float e = 0.008;
	NORMAL = normalize(vec3(top(p - vec2(e, 0.0)) - top(p + vec2(e, 0.0)), 2.0 * e, top(p - vec2(0.0, e)) - top(p + vec2(0.0, e))));
	slope = clamp(dot(NORMAL, normalize(vec3(-0.55, 0.62, 0.30))) - 0.40, 0.0, 0.5);
	VERTEX.y = top(p);
}

void fragment() {
	vec4 a = texture(paint, at / 0.24);
	float fine = dot(a.rgb, vec3(0.333));
	ALBEDO = min(FLOUR * 1.16 * (0.86 + 0.42 * (fine - 0.55)) * (0.94 + 0.12 * a.a) * (0.84 + 0.62 * slope), vec3(0.96));
	EMISSION = ALBEDO * vec3(1.0, 0.88, 0.70) * 0.16 * aimed;
	vec2 wall = half - abs(at);                      // it lies in the shade of the wood round it, and the wood shows through where it is thin
	float rim = min(wall.x, wall.y) + 0.010 * (fine - 0.5) + 0.004 * sin(at.y * 60.0) * sin(at.x * 41.0);
	ALBEDO = mix(vec3(0.20, 0.125, 0.07), ALBEDO, smoothstep(-0.001, 0.007, rim)) * mix(0.62, 1.0, smoothstep(0.0, 0.045, rim));
	ROUGHNESS = 0.9;
	SPECULAR = 0.05;
}
