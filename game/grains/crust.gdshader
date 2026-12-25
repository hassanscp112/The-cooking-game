// Pieces of golden crust that lie on a heap of rice, where the pictures of the heap say that some came along.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled;

#include "res://cooking/browning.gdshaderinc"

uniform sampler2D grains : filter_nearest_mipmap, repeat_enable;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D tints : filter_linear, repeat_disable, hint_default_black;
uniform bool plain = true;
uniform vec4 tint_all = vec4(0.0);
uniform float field = 0.33;
uniform float wide = 0.15;
uniform float tile = 0.20;
uniform vec3 cake = vec3(0.1, 0.05, 0.0);
uniform vec3 col0 : source_color = vec3(0.8, 0.73, 0.6);
varying vec2 at;
varying flat float own;
varying flat float brown;
varying float side;
varying float rim;

void vertex() {
	vec4 k = INSTANCE_CUSTOM;                                  // place (2), which way, which one
	vec2 p = (k.xy - 0.5) * 2.0 * wide;
	vec2 uv = p / field + 0.5;
	vec2 hd = textureLod(heights, uv, 0.0).rg;
	vec4 tint = plain ? tint_all : textureLod(tints, uv, 0.0);
	float e = 1.0 / 22.0;
	float gx = (textureLod(heights, uv + vec2(e, 0.0), 0.0).r - textureLod(heights, uv - vec2(e, 0.0), 0.0).r) / (2.0 * e * field);
	float gz = (textureLod(heights, uv + vec2(0.0, e), 0.0).r - textureLod(heights, uv - vec2(0.0, e), 0.0).r) / (2.0 * e * field);
	float there = step(0.005, hd.g) * step(fract(k.w * 17.0), clamp((tint.a - 0.01) * 6.5, 0.0, 0.8));
	there *= 1.0 - cake.z * step(length(p), cake.x * 1.05);
	vec3 up = normalize(vec3(-gx, 1.0, -gz) + vec3(fract(k.w * 5.3) - 0.5, 0.0, fract(k.w * 9.1) - 0.5) * 0.75);
	float a = k.z * 6.283;
	vec3 along = vec3(cos(a), 0.0, sin(a));
	along = normalize(along - up * dot(up, along));
	mat3 m = mat3(along, up, cross(along, up));
	float s = there * (0.62 + 0.75 * fract(k.w * 3.1));
	at = VERTEX.xz * s + p * 3.0;
	side = UV.y;
	rim = UV.x;
	own = fract(k.w * 31.7);
	brown = 0.25 + 0.22 * own;
	VERTEX = vec3(p.x, hd.r + 0.0005, p.y) + m * VERTEX * s;
	NORMAL = m * NORMAL;
}

void fragment() {
	vec4 g = texture(grains, at / tile);
	float grain = fract(g.g * 31.7);
	if (rim > 0.72 + 0.34 * g.r) {
		discard;
	}
	vec3 c = col0 * (0.70 + 0.40 * g.r) * mix(0.92, 1.08, grain);
	ALBEDO = browned(c, brown * smoothstep(0.0, 0.8, side) * (0.9 + 0.2 * grain), grain);
	ROUGHNESS = 0.45;
	SPECULAR = 0.35;
}
