// A flat bread that bends. The net lies flat (VERTEX.xz, metres; NORMAL up: its inside, down: its outside); where a point goes to is worked out here,
// so it costs the phone's slow half nothing. flatbread.gd knows the same sums, for whoever has to know where a point is.
// COLOR.r how thick it is there (of 2 cm), .g 0 in its middle 1 at its rim, .b how high a blister stands (of 1 cm)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled;
#include "res://dough/dough.gdshaderinc"
#include "res://cooking/browning.gdshaderinc"

uniform vec4 ways = vec4(1.0, 0.0, 0.0, 0.0);        // how much of each: lies flat, wrapped round something, hung over a line, held at one place
uniform vec4 ways_late = vec4(1.0, 0.0, 0.0, 0.0);   // the same a moment ago: its rim comes last
uniform vec4 roll = vec4(0.2, 0.04, 0.03, 0.0);      // what it is wrapped round: length, width, thickness. shut 0..1
uniform float shut_late = 0.0;
uniform vec4 tube = vec4(0.0, 0.10, 0.09, 0.0);      // rolled up for good: how far 0..1, where its open end is and where its lower end is tucked in, metres from its middle
uniform float tube_late = 0.0;
uniform float pinch = 0.0;                           // a fist closes it at its lower end, however open it is above
uniform mat4 line = mat4(1.0);                       // the line it hangs over is its Z
uniform vec2 over = vec2(0.02, 0.1);                 // how round, and half how long that is
uniform vec4 held = vec4(0.0, 0.0, 0.16, 0.0);       // where it is held, x and z, and how stiff it is
uniform vec3 down = vec3(0.0, -1.0, 0.0);
uniform float thick = 0.0065;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D blisters : filter_linear, repeat_disable;          // where its blisters are on this side and on that, and where flour sticks. It never changes
uniform sampler2D browns : filter_linear, repeat_disable;            // a coarse net, see baking.gd: brown between and on the blisters inside, the same outside
uniform sampler2D dones : filter_linear, repeat_disable;             // and how far it is baked inside and outside
uniform float turned = 0.0;                          // 1: it lies on its other side, its outline and its blisters are seen from behind
uniform float kneaded = 0.75;
uniform float flour = 0.5;
uniform float bubbles = 1.0;                         // how high its blisters stand, 0: a raw sheet
uniform float ground = -100.0;                       // hot iron under it, height in the kitchen: it is soft and lies on that, whatever else is under a corner of it
uniform float blow = 0.0;                            // steam has blown it up like a cushion
uniform vec2 half_ = vec2(0.133, 0.171);
uniform vec4 turn = vec4(1.0, 0.0, 0.0, 0.0);        // it is being turned over: which way, where it folds, how round. No roundness: it isn't
uniform vec2 ends = vec2(0.13, 0.13);                // how far it reaches against that way and along it
uniform vec2 bent = vec2(0.0);                       // it lies on the baker's cushion, or sticks to the wall of the tannour: how much of each
uniform vec4 wall = vec4(4.2, 0.14, 1.0, 0.0);       // how round that wall is (1 / metres), how much wider it gets upwards, and how the bread is turned on it (cos, sin)
uniform vec4 speck_0 = vec4(0.0);                    // herbs and other things that were kneaded in, as in dough.gdshader
uniform vec4 speck_1 = vec4(0.0);
uniform float coarse_0 = 46.0;
uniform float coarse_1 = 46.0;
uniform sampler2D stains : source_color, filter_linear, repeat_disable, hint_default_transparent;
uniform float stained = 0.0;                         // and on which side: `turned` when it ran in
uniform float bitten = -1.0;                         // it is gone up to here, along its length
uniform float aimed = 0.0;

varying vec2 flat_at;
varying vec2 net_at;
varying vec3 own;
varying float side;
varying float rim;

// along a line that is straight, bends, is straight ...: how far to the side and how high after `s`, when it may turn by `most` altogether
vec2 path(float s, float f, float r, float g, float top, float most) {
	vec2 p = vec2(0.0);
	float a = 0.0;
	for (int i = 0; i < 4; i++) {
		float l = min(s, i == 0 ? f : i % 2 == 1 ? g : top);
		p += vec2(cos(a), sin(a)) * l;
		s -= l;
		float t = min(s / r, min(1.5708, max(most - a, 0.0)));
		p += r * vec2(sin(a + t) - sin(a), cos(a) - cos(a + t));
		a += t;
		s -= t * r;
	}
	return p + vec2(cos(a), sin(a)) * s;
}

vec3 wrapped(vec2 q, float shut) {
	shut = mix(shut, 1.0, pinch * smoothstep(0.030, 0.085, q.y));
	float e = smoothstep(roll.x * 0.5 - 0.02, roll.x * 0.5 + 0.045, abs(q.y)) * smoothstep(0.35, 1.0, shut);
	float w = max(roll.y * (1.0 - 0.30 * e), 0.014);
	float t = max(roll.z * (1.0 - 0.55 * e), 0.012);
	float r = min(w, t) * 0.5;
	float left = step(q.x, 0.0) * thick * 1.2;       // this side comes to lie over the other
	float most = left > 0.0 ? 1.45 * smoothstep(0.0, 0.5, shut) + 3.3 * smoothstep(0.62, 1.0, shut) : 1.45 * smoothstep(0.0, 0.5, shut) + 3.3 * smoothstep(0.5, 0.82, shut);
	vec2 p = path(abs(q.x), w * 0.5 - r, r + left, max(t - 2.0 * r - left, 0.0), w - 2.0 * r + 2.0 * left, most);
	return vec3(left > 0.0 ? -p.x : p.x, p.y, q.y);
}

// once round something with flat top and floor and round sides, from the middle of the floor: how far to the side, how high, which way it runs
vec3 around(float s, float f, float r, float most) {
	vec2 p = vec2(min(s, f), 0.0);
	s = max(s - f, 0.0);
	float a = min(s / r, clamp(most, 0.0, 3.14159));
	p += r * vec2(sin(a), 1.0 - cos(a));
	s -= a * r;
	if (a > 3.1415) {
		float l = min(s, 2.0 * f);
		p.x -= l;
		s -= l;
		float t = min(s / r, clamp(most - 3.14159, 0.0, 3.14159));
		p -= r * vec2(sin(t), 1.0 - cos(t));
		a += t;
		s -= t * r;
	}
	return vec3(p + vec2(cos(a), sin(a)) * s, a);
}

// Rolled up: its lower end is folded in over the food, the side at -X comes over it, then all of it is rolled towards +X, once round.
// The same sums as in flatbread.gd
vec3 rolled(vec2 q, float u) {
	float in_ = smoothstep(0.0, 0.24, u);
	float near_ = smoothstep(0.16, 0.54, u);
	float on = clamp((u - 0.46) / 0.54, 0.0, 1.0);
	float t = min(roll.y, roll.z);
	float r = t * 0.5;
	float f = roll.y * 0.5 - r;
	float all = 4.0 * f + 6.28318 * r;
	vec2 n = q / max(length(q), 1e-5);                // its net is a square that was drawn round: back to that, so that the open end is straight
	float m = min(pow(pow(abs(q.x) / half_.x, 2.5) + pow(abs(q.y) / half_.y, 2.5), 0.4), 1.0);
	vec2 sq = n * m / max(max(abs(n.x), abs(n.y)), 1e-4);
	float x = mix(q.x, sq.x * half_.x, 0.45 * near_);
	float z = q.y;
	float deep = 0.0;
	float d = thick * 0.74;                          // one layer
	float over_ = d * x / all;                       // the layers lie on one another like a snail's house
	if (z < 0.0) {
		z = mix(z, sq.y * tube.y, near_);
		over_ += 0.007 * on * smoothstep(0.55, 1.0, -sq.y) * (0.6 + 0.4 * sin(x * 60.0));
	} else {
		float rr = r + over_ * near_;                 // the outer layers lie round the inner ones at this end too
		float s = z - (tube.z - r);
		if (s > 0.0) {
			float b = min(s / rr, 3.14159 * in_);
			float left = s - b * rr;
			z = tube.z - r + rr * sin(b) + left * cos(b);
			deep = rr * (1.0 - cos(b)) + left * sin(b);
			float most = rr - 0.0035;
			deep = mix(deep, min(deep, most), near_);
			z -= near_ * 0.0045 * smoothstep(0.55, 1.0, deep / rr) * (1.0 + 0.55 * sin(x * 115.0));      // gathered in the middle of the end
		}
	}
	float c = all * on;                              // so much of it is rolled up beyond its middle
	float a = c - x;
	vec3 at;
	if (a >= 0.0) {
		float most = on > 0.0 ? 6.3 : 6.3 * near_;
		at = around(on > 0.0 ? mod(a, all) : a, f, r, most);
		at.x = -at.x;
	} else {
		at = around(-a, f, r, 3.1 * smoothstep(0.80, 1.0, on));
	}
	vec2 out_ = vec2(sin(at.z) * (a >= 0.0 ? -1.0 : 1.0), -cos(at.z));
	vec2 p = at.xy + out_ * (over_ - deep);
	return vec3(p.x, p.y + d * on, z);
}

vec3 hung(vec2 q) {
	vec2 p = path(abs(q.x), 0.0, over.x + thick, 1.0, 0.0, 1.42);
	float far = max(abs(q.y) - over.y, 0.0);
	float t = min(far / 0.035, 1.25);
	float z = min(abs(q.y), over.y) + 0.035 * sin(t) + max(far - t * 0.035, 0.0) * cos(t);
	float y = -p.y - 0.035 * (1.0 - cos(t)) - max(far - t * 0.035, 0.0) * sin(t);
	float fold = 0.007 * sin(q.y * 34.0 + sign(q.x)) * smoothstep(0.02, 0.10, p.y);
	return (line * vec4(sign(q.x) * (p.x + fold), y, sign(q.y) * z, 1.0)).xyz;
}

vec3 carried(vec2 q) {
	vec2 d = q - held.xy;
	float s = max(length(d), 1e-4);
	d /= s;
	float r = held.z * (1.0 + 0.22 * sin(3.0 * atan(d.y, d.x) + 1.0));
	float t = min(s / r, 1.30);
	float on = max(s - t * r, 0.0);
	float out_ = r * sin(t) + on * cos(t);
	float low = r * (1.0 - cos(t)) + on * sin(t);
	return vec3(held.x + d.x * out_, 0.0, held.y + d.y * out_) + down * low;
}

// one edge comes up and goes over all the rest, until it lies on its other side round the same middle
vec3 turning(vec2 q) {
	float s = dot(q, turn.xy);
	float u = (turn.z + ends.x) / (ends.x + ends.y);
	float r = turn.w;
	float l = max(turn.z - s, 0.0);
	float a = min(l / r, 3.14159);
	float x = l > 0.0 ? turn.z - r * sin(a) + max(l - 3.14159 * r, 0.0) : s;
	x += 3.14159 * r * u - 2.0 * ends.y * u;
	vec2 p = q + turn.xy * (x - s);
	return vec3(p.x, r * (1.0 - cos(a)) - thick * smoothstep(0.6, 1.0, u), p.y);
}

vec3 bend(vec3 p) {
	if (bent.x > 0.001) {
		float s = length(p.xz);                               // half an egg, 13.6 cm wide and 5.2 deep, and up its side
		float u = min(s / 0.153, 1.0);
		float t = 1.5708 * u * (0.728 + 0.272 * pow(u, 3.2));
		p = mix(p, vec3(p.x / max(s, 1e-4) * 0.136 * sin(t), 0.052 * (1.0 - cos(t)) + max(s - 0.153, 0.0) + p.y, p.z / max(s, 1e-4) * 0.136 * sin(t)), bent.x);
	}
	if (bent.y > 0.001) {
		float x = p.x * wall.z + p.z * wall.w;            // along the wall, and down it
		float z = p.z * wall.z - p.x * wall.w;
		float r = 1.0 / wall.x - wall.y * z;
		float a = x / r;
		float to = r * sin(a) - p.y * sin(a);
		p = mix(p, vec3(to * wall.z - z * wall.w, r * (1.0 - cos(a)) + p.y * cos(a), to * wall.w + z * wall.z), bent.y);
	}
	return p;
}

vec3 lying(vec2 q, float m, float up) {
	vec3 p = turn.w > 0.0 ? turning(q) : vec3(q.x, 0.0, q.y);
	p.y += bubbles * (0.0016 + 0.0016 * sin(q.x * 43.0 + 1.3) * sin(q.y * 37.0) + 0.004 * m * m * m * (0.5 + 0.5 * sin(atan(q.y, q.x) * 4.0 + 0.8)));
	if (blow > 0.0) {
		vec2 o = q / half_;
		p.y += up * blow * 0.52 * min(half_.x, half_.y) * pow(max(1.0 - dot(o, o), 0.0), 0.85);
	}
	return bent == vec2(0.0) ? p : bend(p);
}

vec3 goes(vec2 q, float m, vec4 w, float shut, float up) {
	vec3 p = vec3(0.0);
	if (w.x > 0.001) { p += w.x * lying(q, m, up); }
	if (w.y > 0.001) {
		float u = mix(tube.x, tube_late, m);
		float k = smoothstep(0.0, 0.10, u);
		p += w.y * (k > 0.0 ? k * rolled(q, u) : vec3(0.0));
		p += w.y * (k < 1.0 ? (1.0 - k) * wrapped(q, shut) : vec3(0.0));
	}
	if (w.z > 0.001) { p += w.z * hung(q); }
	if (w.w > 0.001) { p += w.w * carried(q); }
	return p;
}

void vertex() {
	net_at = VERTEX.xz;
	vec2 q = vec2(net_at.x * (1.0 - 2.0 * turned), net_at.y);
	flat_at = q;
	side = step(0.0, NORMAL.y);
	rim = COLOR.g;
	vec4 w = mix(ways, ways_late, rim);
	float shut = mix(roll.w, shut_late, rim);
	const float e = 0.005;
	vec3 at[5];                                      // itself, and its neighbours at +x, -x, +z, -z. In a loop, so that the graphics card has to prepare it once and not five times
	for (int i = 0; i < 5; i++) {
		at[i] = goes(q + (i == 0 ? vec2(0.0) : (i < 3 ? vec2(e, 0.0) : vec2(0.0, e)) * (i % 2 == 1 ? 1.0 : -1.0)), rim, w, shut, side);
	}
	vec3 p = at[0];
	vec3 n = normalize(cross(at[3] - at[4], at[1] - at[2]) + vec3(0.0, 1e-9, 0.0));
	p.y += CUSTOM0.x;                                // one of a pile
	own = p;
	VERTEX = p + n * (side > 0.5 ? COLOR.b * 0.010 * bubbles * (1.0 - 0.7 * tube.x) : -COLOR.r * 0.020 * thick / 0.0065 * (1.0 - 0.26 * smoothstep(0.4, 1.0, tube.x)));
	NORMAL = side > 0.5 ? n : -n;
	if (ground > -50.0) {
		float y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
		VERTEX.y += max(ground + side * thick * 0.8 - y, 0.0) / max(MODEL_MATRIX[1].y, 0.5);
	}
}

void fragment() {
	float edge = bitten + 0.013 * abs(sin(own.x * 62.0 + 0.6)) + 0.008 * sin(own.y * 95.0 + 1.0) + 0.004 * sin(own.x * 210.0 + own.y * 160.0);
	if (own.z < edge) {
		discard;
	}
	vec2 u = flat_at / 0.40 + 0.5;
	bool other = (side > 0.5) == (turned > 0.5);     // the side that lay on the iron first
	vec4 a = texture(paint, net_at / 0.24 + (other ? 0.0 : 0.37));
	vec4 a2 = texture(paint, net_at.yx / 0.10 + 0.2);
	float grain = clamp(0.5 + (a.a - 0.5) * 0.9 + (a2.a - 0.5) * 0.9, 0.0, 1.0);
	vec4 on = texture(blisters, net_at / 0.40 + 0.5);
	vec4 bb = texture(browns, u) * 1.28;
	vec2 dd = texture(dones, u).rg;
	float done = side > 0.5 ? dd.r : dd.g;
	float brown = side > 0.5 ? mix(bb.r, bb.g, other ? on.g : on.r) : mix(bb.b, bb.a, other ? on.g : on.r);
	vec3 raw = dough_skin(a, kneaded, flour * 0.5, 1.0);
	vec3 crust = vec3(0.66, 0.525, 0.325) * (0.82 + 0.34 * grain);
	vec3 c = mix(raw, crust, smoothstep(0.05, 0.9, done));
	if (speck_0.a > 0.0) {
		c = mix(c, speck_0.rgb * 0.85, bits(net_at / 0.24, speck_0.a, 0.0, coarse_0) * 0.9);
	}
	if (speck_1.a > 0.0) {
		c = mix(c, speck_1.rgb * 0.85, bits(net_at / 0.24, speck_1.a, 17.3, coarse_1) * 0.9);
	}
	c = browned(c, brown * (0.80 + 0.4 * a2.a), grain);
	c = mix(c, vec3(dot(c, vec3(0.36, 0.52, 0.12))) * vec3(1.12, 0.98, 0.74), 0.42 * smoothstep(0.03, 0.20, brown) * (1.0 - smoothstep(0.40, 0.75, brown)));      // flour goes golden paler than fat does
	c = mix(c, FLOUR, flour * on.b * (0.5 + a.a) * (1.0 - smoothstep(0.1, 0.5, brown)) * 0.55);
	vec4 s = texture(stains, net_at / 0.40 + 0.5);
	float in_ = (side > 0.5) == (abs(stained - turned) < 0.5) ? s.a : smoothstep(0.55, 1.0, s.a) * 0.7;      // a lot of sauce comes through
	c = mix(c, s.rgb * (0.62 + 0.5 * grain), in_ * 0.92);
	c *= mix(1.0, 0.86, rim * rim);
	if (FRONT_FACING == (turned > 0.5)) {                             // only where it is bitten off one sees its inside
		c = vec3(0.70, 0.60, 0.42) * (0.75 + 0.4 * a2.a);
	}
	ALBEDO = c;
	EMISSION = c * vec3(1.0, 0.88, 0.70) * 0.11 * aimed;
	ROUGHNESS = mix(0.72, 0.30, in_);
	SPECULAR = 0.10 + 0.35 * in_;
}
