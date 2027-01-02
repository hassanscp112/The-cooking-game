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
uniform float toast = 0.0;               // and all the rest: dry grains that somebody stirred in a hot pan
uniform vec3 cake = vec3(0.1, 0.05, 0.0);   // turned over in one piece: how wide it is, how high its top is, and how much that is so
uniform float cut = 0.0;                 // 1: somebody has taken some of the cake, its top is as high as the pictures say
uniform float soft = 0.0;                // 1: cooked. Soft grains lie close and shade each other less
uniform vec4 wells[4];                   // where the boiling water comes up: x, y, how hard, how wide, seen from the middle, 1 is the wall. The same as in soup.gdshader
uniform float boil = 0.0;                // how hard it boils: there the heap is lifted and its grains are thrown about
uniform float level = -1.0;              // metres, how high the water stands in the vessel: what is under it or just over it is wet
varying vec2 at;
varying float high;
varying vec2 uv_;
varying vec3 leans;                      // which way its top looks, in the vessel

float wide_at(float y) {
	for (int i = 0; i < walls - 1; i++) {
		if (y <= wall[i + 1].y) {
			return mix(wall[i].x, wall[i + 1].x, clamp((y - wall[i].y) / max(wall[i + 1].y - wall[i].y, 1e-5), 0.0, 1.0));
		}
	}
	return wall[walls - 1].x;
}

// how hard it comes up here, and which way the grains are pushed
vec3 comes_up(vec2 q) {
	vec3 all = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 d = q - wells[i].xy;
		float much = clamp(wells[i].z, 0.0, 1.6) * exp(-dot(d, d) / (wells[i].w * wells[i].w * 1.6 + 0.002));
		all += vec3(d / (length(d) + 0.05) * much, much);
	}
	return all;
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
	if (cake.z > 0.0) {                                    // a round cake with a straight side: some rings are its top, one its edge, one its foot. The rest is what lies beside it
		float t = length(d);
		vec2 way = d / max(t, 1e-4);
		float last = wall[walls - 1].x;
		float one = field / 22.0;
		float k = t < 0.66 ? t / 0.637 * 0.955 * cake.x : t < 0.75 ? cake.x : t < 0.84 ? 1.02 * cake.x : mix(1.02 * cake.x, last, (t - 0.80) / 0.20);
		k = min(k, last);
		float read = t < 0.84 ? min(k, cake.x - one * 1.1) : min(k + one * 0.95, last);      // the pictures are coarse: at its edge they already sink
		vec2 uv = way * read / field + 0.5;
		float there = textureLod(heights, uv, 0.0).r;
		float top_ = mix(cake.y, there, cut);
		float hh = t < 0.60 ? top_ : t < 0.66 ? top_ - 0.0015 : t < 0.75 ? max(top_ - 0.006, wall[0].y) : t < 0.84 ? 0.0 : there;
		at = mix(at, way * k, cake.z);
		uv_ = mix(uv_, uv, cake.z);
		h = mix(h, hh, cake.z);
		gx = textureLod(heights, uv + vec2(e, 0.0), 0.0).r - textureLod(heights, uv - vec2(e, 0.0), 0.0).r;
		gz = textureLod(heights, uv + vec2(0.0, e), 0.0).r - textureLod(heights, uv - vec2(0.0, e), 0.0).r;
		vec3 n = normalize(vec3(way.x, t < 0.60 ? 60.0 : t < 0.66 ? 1.0 : 0.15, way.y));
		vec3 m = normalize(vec3(-gx, 2.0 * e * field, -gz));
		NORMAL = normalize(mix(NORMAL, t < 0.60 || t >= 0.84 ? mix(n, m, cut) : n, cake.z));
	}
	if (boil > 0.005 && cake.z < 0.01) {
		vec2 q = at / wall[walls - 1].x;
		const float S = 0.06;
		float up0 = comes_up(q).z;
		float shakes = 0.72 + 0.28 * sin(TIME * 13.0 + q.x * 5.0 + q.y * 3.0);
		float inner = 1.0 - smoothstep(0.86, 1.0, length(q));
		h += boil * inner * (0.0110 * min(up0, 1.3) * shakes + 0.0010 * sin(TIME * 8.3 + q.x * 11.0) * sin(TIME * 6.7 + q.y * 9.0));
		vec2 g_ = vec2(comes_up(q + vec2(S, 0.0)).z, comes_up(q + vec2(0.0, S)).z) - up0;
		NORMAL = normalize(NORMAL - vec3(g_.x, 0.0, g_.y) / (S * wall[walls - 1].x) * 0.0110 * boil * inner);
	}
	high = h;
	leans = NORMAL;
	VERTEX = vec3(at.x, h, at.y);
}

void fragment() {
	vec2 u = at / tile;
	if (abs(normalize(leans).y) < 0.5 && cake.z < 0.01) {  // in a tipped scoop it stands steep: seen from above its grains would be long streaks there
		u = vec2(abs(leans.x) > abs(leans.z) ? at.y : at.x, high) / tile;
	}
	float solid = cake.z * step(length(at), cake.x * 1.019);
	if (solid > 0.5 && length(at) > cake.x * 0.965) {      // its side
		u = vec2(atan(at.y, at.x) * cake.x, high) / tile;
	}
	vec4 g = texture(grains, u);
	float jumps = 0.0;
	if (boil > 0.005 && solid < 0.5) {                     // the grains are carried off from where it comes up, and new ones come after them: two pictures take turns, grain by grain
		vec3 up = comes_up(at / wall[walls - 1].x);
		jumps = boil * min(up.z, 1.0);
		vec2 v = (up.xy * 0.040 + 0.0035 * vec2(sin(TIME * 5.1 + at.y * 90.0), sin(TIME * 4.3 + at.x * 80.0))) * boil;
		float one = fract(TIME * 1.3);
		float two = fract(one + 0.5);
		vec2 u1 = (at - v * (one - 0.5)) / tile;
		vec2 u2 = (at - v * (two - 0.5)) / tile + vec2(0.37, 0.61);
		vec4 g1 = texture(grains, u1);
		vec4 g2 = texture(grains, u2);
		bool first = fract(g1.g * 17.3) > abs(one * 2.0 - 1.0);
		u = first ? u1 : u2;
		g = first ? g1 : g2;
	}
	float deep = cake.z > 0.5 ? mix(solid * 0.03, texture(heights, uv_).g, cut) : texture(heights, uv_).g;
	if (deep < 0.0004 + 0.0042 * (1.0 - g.b)) {              // at its edge it thins out grain by grain
		discard;
	}
	vec4 share = plain ? share_all : texture(shares, uv_);
	vec4 tint = plain ? tint_all : texture(tints, uv_);
	solid *= mix(1.0, smoothstep(0.06, 0.24, tint.a), cut);     // where a piece came off lies the white rice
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
	float pale = step(who, share.r);                       // grains are the brightest thing in a pot, what is mixed with them is not
	c *= mix(mix(vec3(0.34), vec3(0.50), pale), mix(vec3(0.80, 0.74, 0.64), vec3(0.96, 0.95, 0.95), pale), soft) + mix(vec3(0.80 - 0.04 * pale), vec3(0.32, 0.37, 0.44), soft) * s;
	float brown = cake.z > 0.5 && cut > 0.5 ? 0.0 : tint.a < 0.34 ? 0.0 : tint.a * (0.80 + 0.36 * own);      // a little of it lies on top in pieces, see crust.gdshader
	brown = max(brown, toast * (0.62 + 0.72 * own));       // no two grains lay on the iron equally long
	if (solid > 0.5) {                                     // golden here, brown there, and paler down its side
		vec2 w = at * 21.0;
		float n = 0.5 + 0.25 * sin(w.x + 2.1 * sin(w.y * 0.7)) + 0.25 * sin(w.y * 1.3 + 1.7 * sin(w.x * 0.9));
		brown = crust * (0.62 + 0.46 * n) * (0.90 + 0.2 * own);
		brown *= mix(1.0, smoothstep(0.35, 1.0, high / cake.y) * 0.8, step(cake.x * 0.965, length(at)));
	}
	if (cake.z < 0.5) {
		brown = max(brown, crust * (1.0 - smoothstep(0.0045, 0.0105, deep)));
	}
	if (holes > 0.02) {
		vec2 q = at / 0.023;
		vec2 i = floor(q);
		vec2 k = fract(sin(vec2(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)))) * 43758.5);
		float r = 0.0036 * step(fract(k.x * 7.7), holes * 0.62) * (0.7 + 0.6 * k.y);
		float d = length(q - i - 0.3 - 0.4 * k) * 0.023;
		r *= 1.0 + 0.35 * boil * sin(TIME * (6.0 + 5.0 * k.x) + k.y * 40.0);      // as long as steam comes through they open and shut
		c *= 1.0 - 0.80 * (1.0 - smoothstep(r * 0.55, r * 1.25 + 0.0001, d));
	}
	c = browned(c, brown, own);
	ALBEDO = c;
	float soaked = smoothstep(level + 0.0045, level - 0.0005, high) * step(0.0, level);
	soaked = max(soaked, min(jumps * 1.2, 1.0) * step(0.0, level));      // where it comes up it is wet as well
	ALBEDO *= mix(1.0, 0.88, soaked);
	float wet = clamp(max(max(shine, soaked), tint.b * 0.6 + red * 0.25), 0.0, 1.0);
	SPECULAR = 0.12 + 0.35 * wet;
	ROUGHNESS = mix(0.85, 0.34, wet);
	float e = 1.0 / 256.0;
	float hx = texture(grains, u + vec2(e, 0.0)).b - g.b;
	float hy = texture(grains, u + vec2(0.0, e)).b - g.b;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(hx, 0.0, hy, 0.0)).xyz * 1.5 * bump * (1.0 - 0.45 * soft) * (1.0 - 0.8 * fine));
}
