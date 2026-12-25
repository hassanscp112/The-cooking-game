// Single grains that lie on top of a heap: they give it an edge against what is behind it. The heap's pictures say where they are.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_back;

#include "res://cooking/browning.gdshaderinc"

uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D shares : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D tints : filter_linear, repeat_disable, hint_default_black;
uniform bool plain = true;
uniform vec4 share_all = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 tint_all = vec4(0.0);
uniform float field = 0.33;
uniform float wide = 0.15;
uniform float size = 1.0;
uniform float loose = 1.0;               // how many of them there are
uniform vec3 col0 : source_color = vec3(0.8, 0.73, 0.6);
uniform vec3 col1 : source_color = vec3(0.56, 0.17, 0.12);
uniform vec3 col2 : source_color = vec3(0.2, 0.36, 0.09);
uniform vec3 col3 : source_color = vec3(0.83, 0.76, 0.64);
uniform float crust = 0.0;
varying flat vec3 colour;

void vertex() {
	vec4 k = INSTANCE_CUSTOM;                                  // place (2), which way, which one
	vec2 uv = (k.xy - 0.5) * 2.0 * wide / field + 0.5;
	vec2 hd = textureLod(heights, uv, 0.0).rg;
	float e = 1.0 / 22.0;
	float gx = (textureLod(heights, uv + vec2(e, 0.0), 0.0).r - textureLod(heights, uv - vec2(e, 0.0), 0.0).r) / (2.0 * e * field);
	float gz = (textureLod(heights, uv + vec2(0.0, e), 0.0).r - textureLod(heights, uv - vec2(0.0, e), 0.0).r) / (2.0 * e * field);
	float there = step(0.0035, hd.g) * step(fract(k.w * 17.0), loose);
	vec3 up = normalize(vec3(-gx, 1.0, -gz));
	float a = k.z * 6.283;
	vec3 along = normalize(vec3(cos(a), 0.0, sin(a)) - up * dot(up, vec3(cos(a), 0.0, sin(a))));
	along = normalize(along + up * (fract(k.w * 5.3) - 0.35) * 0.7);
	vec3 side = normalize(cross(up, along));
	up = cross(along, side);
	mat3 m = mat3(along, up, side);
	VERTEX = vec3((k.x - 0.5) * 2.0 * wide, hd.r + 0.0006, (k.y - 0.5) * 2.0 * wide) + m * VERTEX * size * there * (0.85 + 0.3 * fract(k.w * 3.1));
	NORMAL = m * NORMAL;
	vec4 share = plain ? share_all : textureLod(shares, uv, 0.0);
	vec4 tint = plain ? tint_all : textureLod(tints, uv, 0.0);
	float who = fract(k.w * 7.13);
	vec3 c = who < share.r ? col0 : who < share.r + share.g ? col1 : who < share.r + share.g + share.b ? col2 : col3;
	float own = fract(k.w * 31.7);
	c *= mix(0.95, 1.12, own);
	c = mix(c, c * vec3(1.02, 0.66, 0.10), clamp(tint.r * (0.55 + 0.9 * own), 0.0, 1.0));
	c = mix(c, c * vec3(0.66, 0.20, 0.085) + vec3(0.045, 0.0, 0.0), clamp(tint.g * (0.7 + 0.6 * own), 0.0, 1.0));
	float brown = tint.a < 0.34 ? (fract(k.w * 97.3) < tint.a * 1.9 ? 0.60 : 0.0) : tint.a * (0.80 + 0.36 * own);
	colour = browned(c, max(brown, crust * (1.0 - smoothstep(0.0045, 0.0105, hd.g))), own);
}

void fragment() {
	ALBEDO = colour;
}
