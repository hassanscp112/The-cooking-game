// The top of whatever lies loose in a vessel. The net lies flat; a small picture says how high it stands at each place.
// Which grain a dot belongs to is in grains.png, so every grain is one thing: rice, meat, a bit of green or onion.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_back;

#include "res://cooking/browning.gdshaderinc"

uniform sampler2D grains : filter_nearest_mipmap, repeat_enable;
uniform sampler2D heights : filter_linear, repeat_disable;      // r how high, g how deep, metres
uniform sampler2D shares : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D tints : filter_linear, repeat_disable, hint_default_black;
uniform bool plain = true;
uniform vec4 share_all = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 tint_all = vec4(0.0);
uniform float field = 0.33;              // how many metres the pictures are wide
uniform vec2 wall[8];                    // the vessel's inside: radius, height
uniform int walls = 3;
uniform float tile = 0.20;               // metres one picture of grains covers
uniform float bump = 1.0;
uniform float fine = 0.0;                // 1: flour, no grains to be seen
uniform vec3 col0 : source_color = vec3(0.8, 0.73, 0.6);
uniform vec3 col1 : source_color = vec3(0.56, 0.17, 0.12);
uniform vec3 col2 : source_color = vec3(0.2, 0.36, 0.09);
uniform vec3 col3 : source_color = vec3(0.83, 0.76, 0.64);
uniform float mush = 0.0;                // the grains run together
uniform float shine = 0.0;               // wet or oily
uniform float holes = 0.0;               // the steam has made itself ways out
uniform float crust = 0.0;               // how brown the layer on the hot floor is
uniform vec3 cake = vec3(0.1, 0.05, 0.0);   // turned over in one piece: how wide it is, how high its top is, and how much that is so
varying vec2 at;
varying float high;
varying vec2 uv_;

float wide_at(float y) {
	for (int i = 0; i < walls - 1; i++) {
		if (y <= wall[i + 1].y) {
			return mix(wall[i].x, wall[i + 1].x, clamp((y - wall[i].y) / max(wall[i + 1].y - wall[i].y, 1e-5), 0.0, 1.0));
		}
	}
	return wall[walls - 1].x;
}

void vertex() {
	vec2 d = VERTEX.xz;
	float h = textureLod(heights, d * wall[walls - 1].x / field + 0.5, 0.0).r;
	float r = wide_at(h) + 0.0012;
	h = textureLod(heights, d * r / field + 0.5, 0.0).r;
	r = wide_at(h) + 0.0012;
	at = d * r;
	uv_ = at / field + 0.5;
	h = textureLod(heights, uv_, 0.0).r;
	float e = 1.0 / 22.0;
	float gx = textureLod(heights, uv_ + vec2(e, 0.0), 0.0).r - textureLod(heights, uv_ - vec2(e, 0.0), 0.0).r;
	float gz = textureLod(heights, uv_ + vec2(0.0, e), 0.0).r - textureLod(heights, uv_ - vec2(0.0, e), 0.0).r;
	NORMAL = normalize(vec3(-gx, 2.0 * e * field, -gz));
	if (cake.z > 0.0) {                                    // a round cake with a straight side: some rings are its top, one its edge, one its foot
		float t = length(d);
		vec2 way = d / max(t, 1e-4);
		float top_ = textureLod(heights, vec2(0.5), 0.0).r;
		float k = t < 0.66 ? t / 0.637 * 0.955 : t < 0.75 ? 1.0 : t < 0.84 ? 1.02 : 1.02 + (t - 0.8);
		float hh = t < 0.60 ? cake.y : t < 0.66 ? cake.y - 0.0015 : t < 0.75 ? cake.y - 0.006 : 0.0;
		at = mix(at, way * min(k * cake.x, wall[walls - 1].x), cake.z);
		h = mix(h, hh, cake.z);
		NORMAL = normalize(mix(NORMAL, normalize(vec3(way.x, t < 0.60 ? 60.0 : t < 0.66 ? 1.0 : 0.15, way.y)), cake.z));
	}
	high = h;
	VERTEX = vec3(at.x, h, at.y);
}

void fragment() {
	vec2 u = at / tile;
	float solid = cake.z * step(length(at), cake.x * 1.019);
	if (solid > 0.5 && length(at) > cake.x * 0.965) {      // its side
		u = vec2(atan(at.y, at.x) * cake.x, high) / tile;
	}
	vec4 g = texture(grains, u);
	float deep = cake.z > 0.5 ? solid * 0.03 : texture(heights, uv_).g;
	if (deep < 0.0004 + 0.0042 * (1.0 - g.b)) {              // at its edge it thins out grain by grain
		discard;
	}
	vec4 share = plain ? share_all : texture(shares, uv_);
	vec4 tint = plain ? tint_all : texture(tints, uv_);
	share /= max(share.r + share.g + share.b + share.a, 0.001);
	float who = fract(g.g * 7.13);                              // which grain, 0 to 1
	vec3 c = who < share.r ? col0 : who < share.r + share.g ? col1 : who < share.r + share.g + share.b ? col2 : col3;
	float own = mix(fract(g.g * 31.7), 0.5, fine);            // flour has no single grains
	c *= mix(0.90, 1.10, own);
	// yellow and red don't lie on it like paint: some grains drink more of it than others
	float y = clamp(tint.r * (0.55 + 0.9 * own), 0.0, 1.0);
	c = mix(c, c * vec3(1.02, 0.66, 0.10), y);
	float red = clamp(tint.g * (0.7 + 0.6 * own), 0.0, 1.0);
	c = mix(c, c * vec3(0.66, 0.20, 0.085) + vec3(0.045, 0.0, 0.0), red);
	c *= mix(1.0, 0.80, clamp(tint.b, 0.0, 1.0));
	float s = mix(g.r, 0.84 + 0.10 * g.r, max(fine, mush * 0.55));
	s = mix(s, 0.86 + 0.07 * sin(at.x * 61.0 + 2.0 * sin(at.y * 43.0)) * sin(at.y * 57.0 + 1.3), fine);
	s = mix(s, 0.5 * s + 0.36, step(share.r, who) * share.g * 0.6);
	s = mix(s, 0.66 + 0.30 * s, solid);                    // pressed flat by the pot
	c *= 0.22 + 0.86 * s;
	float sheet = fract(sin(dot(floor(at / 0.0085 + 0.35 * vec2(own, who)), vec2(12.99, 78.23))) * 43758.5);
	float brown = tint.a < 0.34 ? (sheet < tint.a * 1.9 ? 0.60 : 0.0) : tint.a * (0.80 + 0.36 * own);      // a little of it: golden pieces between white grains
	if (solid > 0.5) {                                     // golden here, brown there, and paler down its side
		vec2 w = at * 21.0;
		float n = 0.5 + 0.25 * sin(w.x + 2.1 * sin(w.y * 0.7)) + 0.25 * sin(w.y * 1.3 + 1.7 * sin(w.x * 0.9));
		brown = crust * (0.62 + 0.46 * n) * (0.90 + 0.2 * own);
		brown *= mix(1.0, smoothstep(0.35, 1.0, high / cake.y) * 0.8, step(cake.x * 0.965, length(at)));
	}
	brown = max(brown, crust * (1.0 - smoothstep(0.0045, 0.0105, deep)));
	if (holes > 0.02) {
		vec2 q = at / 0.023;
		vec2 i = floor(q);
		vec2 k = fract(sin(vec2(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)))) * 43758.5);
		float r = 0.0036 * step(fract(k.x * 7.7), holes * 0.62) * (0.7 + 0.6 * k.y);
		float d = length(q - i - 0.3 - 0.4 * k) * 0.023;
		c *= 1.0 - 0.80 * (1.0 - smoothstep(r * 0.55, r * 1.25 + 0.0001, d));
	}
	c = browned(c, brown, own);
	ALBEDO = c;
	float wet = clamp(max(shine, tint.b * 0.6 + red * 0.25), 0.0, 1.0);
	SPECULAR = 0.12 + 0.35 * wet;
	ROUGHNESS = mix(0.85, 0.34, wet);
	float e = 1.0 / 256.0;
	float hx = texture(grains, u + vec2(e, 0.0)).b - g.b;
	float hy = texture(grains, u + vec2(0.0, e)).b - g.b;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(hx, 0.0, hy, 0.0)).xyz * 1.5 * bump * (1.0 - 0.8 * fine));
}
