// Food that has fallen apart in the pan, see pan/sauce.gd: thick, pulpy and wet. Lumps and pale seeds in it, a skin of its own where it has boiled
// down, slow bubbles that burst and leave a ring, and orange fat that gathers along its edge.
shader_type spatial;
#include "res://liquid/wet.gdshaderinc"
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform float most = 0.016;
uniform float wide = 0.15;
uniform vec3 tint : source_color = vec3(0.72, 0.16, 0.05);
uniform float runny = 0.5;               // 1 like soup, 0 a paste
uniform float boil = 0.0;
uniform float dark = 0.0;                // it catches on the bottom
uniform float oil = 0.3;                 // how much fat is in the pan with it
uniform float seeds = 1.0;
uniform float smooth_ = 0.0;             // 1: cream, caramel or a flour sauce, without any lumps
uniform vec4 wells[6];                   // eggs that lie on it: x, z, how wide, how high their underside is
uniform int hollows = 0;
uniform vec3 warmth = vec3(0.46, 0.27, 0.13);
varying vec3 at;

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float raw(vec2 p) {
	return texture(heights, p / (wide * 2.0) + 0.5).r * most;
}

/// lumps: what is thin has none
float pulp(vec2 p) {
	vec2 q = p + 0.004 * vec2(soft_(p * 110.0) - 0.5, soft_(p * 110.0 + 7.0) - 0.5);
	return mix(soft_(q * 95.0) * 0.55 + soft_(q * 210.0 + 3.0) * 0.30 + soft_(q * 430.0) * 0.15, 0.42 + 0.16 * soft_(p * 38.0), smooth_);
}

/// x: how high a bubble stands here, y: the ring it left
vec2 plops(vec2 p, float cell, float fast) {
	vec2 c = floor(p / cell);
	float s = hash(c + 1.3);
	float life = fract(TIME * fast * (0.6 + 0.8 * s) + s * 11.0);
	float turn = floor(TIME * fast * (0.6 + 0.8 * s) + s * 11.0);
	vec2 mid = (c + 0.5 + (vec2(hash(c + turn), hash(c + turn + 4.1)) - 0.5) * 0.5) * cell;
	float on = step(hash(c + turn * 1.7), boil);
	float d = length(p - mid) / cell;
	float r = 0.34 * smoothstep(0.0, 0.5, life);
	float up = sqrt(max(0.0, 1.0 - d * d / max(r * r, 0.0001))) * step(life, 0.55);
	float ring = smoothstep(0.08, 0.0, abs(d - 0.30 - 0.1 * (life - 0.55))) * smoothstep(0.95, 0.55, life) * step(0.55, life);
	return vec2(up, ring) * on;
}

float top(vec2 p) {
	float y = raw(p) * (0.72 + 0.56 * pulp(p));
	for (int i = 0; i < hollows; i++) {
		float far = length(p - wells[i].xy) / wells[i].z + (soft_(p * 75.0 + wells[i].xy * 900.0) - 0.5) * 0.50;      // and laps over its edge here and there
		y = mix(min(y, wells[i].w - 0.0002), y + 0.0022 * step(far, 1.35), smoothstep(0.80, 0.98, far));
	}
	return max(y, 0.0);
}

void vertex() {
	at = VERTEX;
	float h = raw(VERTEX.xz);
	VERTEX.y += h > 0.00015 ? top(VERTEX.xz) + 0.0004 : -0.002;
}

void fragment() {
	vec2 p = at.xz;
	float h = raw(p);
	float l = pulp(p);
	float body = h - 0.0012 * (1.0 - l) - 0.0002;             // its edge follows the lumps
	if (body < 0.0) {
		discard;
	}
	vec2 e = vec2(0.0016, 0.0);
	vec2 b = plops(p, 0.019, 0.9) + vec2(0.7, 0.8) * plops(p + 0.007, 0.011, 1.4);
	vec2 slope = vec2(top(p + e.xy) - top(p - e.xy), top(p + e.yx) - top(p - e.yx)) / 0.0032;
	vec2 bump = vec2(pulp(p + e.xy) - pulp(p - e.xy), pulp(p + e.yx) - pulp(p - e.yx));
	vec3 n = normalize(vec3(-slope.x * 1.2 - bump.x * 0.9, 1.0, -slope.y * 1.2 - bump.y * 0.9));
	if (b.x + b.y > 0.01) {
		vec2 q = vec2(dFdx(b.x), dFdy(b.x));
		n = normalize(n + vec3(q.x, 0.0, -q.y) * -1.6);
	}
	float thin_ = 1.0 - smoothstep(0.0002, 0.0022, body);
	vec3 c = tint * 0.66 + vec3(0.030, 0.034, 0.008) * max(tint.r - tint.g * 1.4, 0.0) * 1.6;      // cooked it is less red than raw
	float soup_ = mix(soft_(p * 46.0 + 9.0), 0.5, smooth_ * 0.7);                                                 // thick here, runny there: soft, or it looks like lava
	vec3 deep = c * vec3(0.84, 0.66, 0.60);
	vec3 pale = c * vec3(1.16, 1.36, 1.20) + vec3(0.020, 0.012, 0.004);
	deep = mix(deep, c * vec3(1.18, 1.14, 1.06), smooth_);
	pale = mix(pale, c * vec3(1.34, 1.32, 1.26), smooth_);
	c = mix(deep, pale, smoothstep(0.15, 0.90, l * 0.72 + soup_ * 0.28));
	c = mix(c, pale * vec3(1.04, 1.06, 0.9), 0.35 * thin_ * runny);
	// seeds, and bits of skin that have rolled up
	vec2 w = p / 0.0062;
	vec2 cell = floor(w);
	vec2 off = (fract(w) - 0.5 - (vec2(hash(cell + 2.2), hash(cell + 5.9)) - 0.5) * 0.6);
	float a = hash(cell + 7.7) * 6.2832;
	off = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * off;
	float seed = step(length(off * vec2(1.0, 1.9)), 0.17) * step(hash(cell + 9.4), 0.30 * seeds * (1.0 - smooth_));
	c = mix(c, vec3(0.66, 0.46, 0.20), seed * 0.8);
	w = p / 0.021;
	cell = floor(w);
	off = (fract(w) - 0.5 - (vec2(hash(cell + 3.1), hash(cell + 8.3)) - 0.5) * 0.5);
	a = hash(cell + 4.4) * 6.2832;
	off = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * off;
	float bend_ = hash(cell + 1.9);
	off.y += off.x * off.x * mix(-1.2, 1.8, bend_) - 0.03 + 0.03 * sin(off.x * 19.0 + bend_ * 9.0);
	float peel = step(abs(off.y), 0.060 * sqrt(max(0.0, 1.0 - pow(off.x / mix(0.14, 0.34, hash(cell + 5.1)), 2.0)))) * step(hash(cell + 6.6), 0.30 * seeds * (1.0 - smooth_));
	c = mix(c, tint * vec3(0.52, 0.24, 0.30), peel * 0.70 * (1.0 - smooth_));
	// it boils down
	c = mix(c, c * vec3(0.42, 0.30, 0.34) + vec3(0.012, 0.007, 0.004), clamp(dark * 1.3 - 0.35 * l - 0.15 * soup_, 0.0, 0.92));
	// bubbles, and the ring of each
	c = mix(c, pale * 1.15, clamp(b.x * 0.35 + b.y * 0.22, 0.0, 1.0));
	// fat comes out of it along the edge
	float fat = oil * smoothstep(0.0013, 0.0003, body) * (0.5 + 0.5 * soft_(p * 160.0));
	c = mix(c, mix(vec3(0.78, 0.30, 0.04), c * 0.8 + vec3(0.16, 0.10, 0.02), smooth_), fat * 0.7);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c;
	float wet = 0.35 + 0.65 * max(runny, max(fat, b.x));
	SPECULAR = 0.55 * wet * (1.0 - 0.6 * dark);
	ROUGHNESS = mix(0.46, 0.20, wet);
	IRRADIANCE = vec4(warmth, 1.0);
	// it is wet: the lantern breaks on its lumps into many small lights
	vec3 look_ = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float gleam = mirror(normalize(n + vec3(bump.x, 0.0, bump.y) * -0.5), look_, 1.0).y;
	float drops = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 q = p * (i == 0 ? 240.0 : 470.0) + float(i) * 7.3;
		vec3 k = vec3(hash(floor(q)), hash(floor(q) + 3.7), hash(floor(q) + 8.1));
		float big = mix(0.10, 0.26, k.x * k.y) * (0.5 + 0.5 * gleam);
		drops = max(drops, smoothstep(big, big * 0.5, length(fract(q) - 0.28 - 0.44 * k.xy)) * step(k.z, 0.04 + 0.62 * gleam * gleam));
	}
	EMISSION = (vec3(1.0, 0.72, 0.46) * drops * (0.06 + 0.50 * gleam) + c * gleam * gleam * 0.5) * wet * (1.0 - 0.7 * dark) + c * 0.10;
}
