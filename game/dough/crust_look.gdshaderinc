// The skin and the inside of bread, from raw to burnt, by place: the same for a dough that lies in the oven (shaped.gdshader) and for the bread it
// becomes (loaf.gdshader). Its shape is that of dough/loaf_form.gd. Before this come dough.gdshaderinc, browning.gdshaderinc and
// DOUGH_PAINT, the picture of dough.
#include "res://oven/firelight.gdshaderinc"
uniform float long_ = 0.10;              // metres from end to end
uniform vec2 half_ = vec2(0.024, 0.024); // in its middle: half as wide, half as high as it is
uniform float low = 0.5;                 // how high its widest place is: 0.5 it is round, less and it has settled
uniform float cap = 0.05;                // so much of each end is rounded, metres
uniform float sharp = 0.5;               // 0.5 its ends are round, 1 they are pointed
uniform float flat_ = 0.0;               // 0 round underneath .. 1 it lies flat

uniform float crusts[40];                // how brown: 8 places round it, 5 along it, see crusting.gd
uniform float baked = 0.0;               // its skin: 0 dough .. 1 crust
uniform float inner = 0.0;               // and its middle: 0 dough .. 1 bread
uniform vec4 slits[8];                   // cut with a knife, from x y to z w: along it and across it, each -1..1
uniform int many = 0;
uniform float rolled = 0.0;              // how far it has rolled over, radians
uniform float slit_wide = 0.0012;        // metres, half as wide as they have opened

uniform float kneaded = 1.0;
uniform float flour = 0.35;
uniform float puff = 0.0;
uniform vec4 speck_0 = vec4(0.0);
uniform vec4 speck_1 = vec4(0.0);
uniform float coarse_0 = 46.0;
uniform float coarse_1 = 46.0;

float shape(float s) {
	float d = clamp((abs(s) - (long_ * 0.5 - cap)) / cap, 0.0, 1.0);
	return pow(max(1.0 - d * d, 0.0), sharp);
}

// how high a place of its outline lies, 0..1
float up_at(float sn, float cs, float low_) {
	float n = 2.0 + 2.0 * flat_;
	return sn > 0.0 ? low_ + (1.0 - low_) * sn : low_ * (1.0 - pow(max(1.0 - pow(abs(cs), n), 0.0), 1.0 / n));
}

// and which way it looks there: x to its side, y up
vec2 way_at(float sn, float cs, float low_) {
	float n = 2.0 + 2.0 * flat_;
	return normalize(sn > 0.0 ? vec2(cs / max(half_.x, 1e-4), sn / max(2.0 * half_.y * (1.0 - low_), 1e-4))
			: vec2(sign(cs) * pow(abs(cs), n - 1.0) / max(half_.x, 1e-4), -pow(max(1.0 - pow(abs(cs), n), 0.0), (n - 1.0) / n) / max(2.0 * half_.y * low_, 1e-4)));
}

// a place in it: x how far out, 0 its middle .. 1 its skin, y the angle round it, z how thick it is there
vec3 round_it_at(vec3 p) {
	float f = max(shape(p.x), 0.02);
	float h = 2.0 * half_.y;
	float y = p.y / h - low * (1.0 - f);
	vec2 q = vec2(p.z / (half_.x * f), y / f - low);
	q.y /= q.y > 0.0 ? 1.0 - low : low;
	vec2 b = abs(q);
	float n = q.y > 0.0 ? 2.0 : 2.0 + 2.0 * flat_;
	return vec3(pow(pow(b.x, n) + pow(b.y, n), 1.0 / n), atan(q.y, q.x), f);
}

float brown_at(float s, float a) {
	float i = fract(a / 6.28319 + 1.0) * 8.0;
	float j = clamp(s / long_ + 0.5, 0.0, 1.0) * 4.0;
	int i0 = int(i) % 8;
	int i1 = (i0 + 1) % 8;
	int j0 = min(int(j), 3);
	float l0 = mix(crusts[j0 * 8 + i0], crusts[j0 * 8 + i1], fract(i));
	float l1 = mix(crusts[j0 * 8 + 8 + i0], crusts[j0 * 8 + 8 + i1], fract(i));
	float b = mix(l0, l1, j - float(j0));
	float tip = smoothstep(0.80, 0.99, abs(s) / long_ * 2.0);                // all eight meet in the point of each end: there it is what they are together
	if (tip > 0.0) {
		int end = s > 0.0 ? 32 : 0;
		float all_ = 0.0;
		for (int k = 0; k < 8; k++) {
			all_ += crusts[end + k];
		}
		b = mix(b, all_ * 0.125, tip);
	}
	return b;
}

// The nearest slit: x 0 outside .. 1 in it, y which side of it one is on, zw square to it, seen from above
vec4 slit_at(vec3 p, float rough) {
	vec4 best = vec4(0.0);
	for (int i = 0; i < many; i++) {
		vec2 a = slits[i].xy * vec2(long_ * 0.5, half_.x);
		vec2 b = slits[i].zw * vec2(long_ * 0.5, half_.x);
		vec2 d = b - a;
		float t = clamp(dot(p.xz - a, d) / max(dot(d, d), 1e-9), 0.0, 1.0);
		vec2 off = p.xz - a - d * t;
		vec2 n = normalize(vec2(-d.y, d.x) + 1e-9);
		float e = t * 2.0 - 1.0;
		float w = slit_wide * (0.25 + 0.75 * sqrt(max(1.0 - e * e * e * e, 0.0))) * (0.86 + 0.28 * rough);
		float in_ = 1.0 - smoothstep(0.72, 1.12, length(off) / w);
		if (in_ > best.x) {
			best = vec4(in_, dot(off, n) / w, n);
		}
	}
	return best;
}

// p: the place, n: which way the skin looks there, both in its own space. Gives the colour. `n` is bent by its bumps, `shine`: 0..1
vec3 bread_skin(vec3 p, inout vec3 n, out float shine, float damp) {
	vec3 r = round_it_at(p);
	float around = abs(fract((r.y + rolled) / 6.28319) * 2.0 - 1.0);         // there and back again, so that it has no seam
	vec2 uv = vec2(p.x, around * 3.14159 * (half_.x + half_.y) * 0.5) / 0.24 + vec2(0.31, 0.17);
	vec4 t = texture(DOUGH_PAINT, uv);
	vec4 t2 = texture(DOUGH_PAINT, uv.yx * 2.3 + 0.2);
	const float w = 3.0 / 256.0;
	float lx = texture(DOUGH_PAINT, uv + vec2(w, 0.0)).a - texture(DOUGH_PAINT, uv - vec2(w, 0.0)).a;
	float ly = texture(DOUGH_PAINT, uv + vec2(0.0, w)).a - texture(DOUGH_PAINT, uv - vec2(0.0, w)).a;
	float grain = clamp(0.5 + (t.a - 0.5) * 0.9 + (t2.a - 0.5) * 0.9, 0.0, 1.0);
	float up = clamp(n.y, 0.0, 1.0);
	vec4 slit = many > 0 && n.y > 0.0 ? slit_at(p, grain) : vec4(0.0);
	vec3 raw = dough_skin(t, kneaded, flour, 0.7);
	vec3 crust = vec3(0.75, 0.575, 0.335) * (0.82 + 0.34 * grain);
	float crusty = smoothstep(0.05, 0.9, baked);
	vec3 c = mix(raw, crust, crusty);
	if (speck_0.a > 0.0) {
		c = mix(c, speck_0.rgb * 0.85, bits(uv, speck_0.a, 0.0, coarse_0) * 0.9);
	}
	if (speck_1.a > 0.0) {
		c = mix(c, speck_1.rgb * 0.85, bits(uv, speck_1.a, 17.3, coarse_1) * 0.9);
	}
	float b = brown_at(p.x, r.y);
	b *= 1.0 - 0.36 * crusty * smoothstep(-0.60, -0.15, n.y) * (1.0 - smoothstep(0.05, 0.70, n.y));         // the belt all round stays paler than the top and the bottom
	b -= 0.05 * smoothstep(0.25, 0.50, b) * (1.0 - smoothstep(0.60, 0.85, b));                               // done well it is a deep gold, not yet the brown of meat
	float dusty = flour * smoothstep(0.42, 0.72, t.a * 0.6 + t2.a * 0.4) * smoothstep(0.1, 0.8, up);        // flour that was on it stays pale
	float lip = many > 0 ? slit.x * (1.0 - slit.x) * 4.0 * step(0.0, slit.y) : 0.0;          // one edge of a slit lifts and gets darker
	b = b * mix(1.0, 0.42, slit.x) + 0.20 * lip * smoothstep(0.10, 0.40, b);
	c = mix(c, mix(vec3(0.60, 0.485, 0.32), vec3(0.98, 0.735, 0.42), crusty) * (0.76 + 0.44 * t2.a), slit.x * 0.9);
	c = browned(c, b * (0.86 + 0.28 * t2.a), mix(0.5, grain, 0.65));             // a crust is smooth, it browns evenly
	c = mix(c, vec3(dot(c, vec3(0.36, 0.52, 0.12))) * vec3(1.20, 0.96, 0.62), 0.16 * smoothstep(0.03, 0.20, b) * (1.0 - smoothstep(0.40, 0.75, b)));
	c = mix(c, FLOUR * vec3(0.80, 0.74, 0.62), dusty * 0.62 * crusty * (1.0 - slit.x) * (1.0 - smoothstep(0.75, 1.0, b)));
	c *= 1.0 - 0.60 * slit.x * (1.0 - smoothstep(0.0, 0.85, abs(slit.y))) * mix(1.0, 0.42, crusty);         // it is dark down there
	c *= 1.0 - 0.16 * damp;
	vec3 bump = vec3(lx, 0.0, ly) * (0.20 + 1.2 * (1.0 - kneaded) + 0.5 * baked);
	n = normalize(n - bump - vec3(slit.z, 0.0, slit.w) * slit.y * slit.x * 0.85);
	shine = mix(0.12 + 0.18 * kneaded + 0.35 * damp, (0.18 + 0.34 * glaze(b, 0.0)) * (1.0 - 0.7 * dusty), baked) * (1.0 - 0.7 * slit.x);
	return c;
}
