// What is inside a pomegranate, a tomato, a lemon, a pumpkin and a cucumber, at every place in it, see food_look.gdshaderinc.
// CONTENT RULE: no cut may show a cross. So walls are odd in number (3 or 9), and in the pomegranate they stand far apart and end before they meet.
// p: the place in the whole food, metres. x: from its middle line, 1 is its widest. e: along that line, -1 .. 1. deep: how far under the skin, as x.
// skin: how far to the skin sideways, as x
// Many other shaders draw this in: a name that one of them has too, such as `far`, `wall` or `packed`, breaks that one. tests/paints.tscn shows it

float speck_of(vec3 spot) {
	return fract(sin(dot(spot, vec3(12.99, 78.23, 37.72))) * 43758.55);
}

vec3 luck_at(vec3 c) {
	return fract(sin(vec3(dot(c, vec3(127.1, 311.7, 74.7)), dot(c, vec3(269.5, 183.3, 246.1)), dot(c, vec3(113.5, 271.9, 124.6)))) * 43758.55);
}

// Things packed side by side, one in each cell: the way to the middle of the nearest, how far to where the next one begins, and which it is
float side_by_side(vec3 q, out vec3 to, out float which) {
	vec3 base = floor(q);
	float a = 9.0;
	float b = 9.0;
	to = vec3(0.0);
	which = 0.0;
	for (int i = 0; i < 27; i++) {
		vec3 c = base + vec3(float(i % 3), float((i / 3) % 3), float(i / 9)) - 1.0;
		vec3 h = luck_at(c);
		vec3 d = c + 0.5 + (h - 0.5) * 0.84 - q;
		float l = dot(d, d);
		if (l < a) {
			b = a;
			a = l;
			to = d;
			which = h.x;
		} else if (l < b) {
			b = l;
		}
	}
	return (sqrt(b) - sqrt(a)) * 0.5;
}

// Seeds with room between them: 0 in the middle of one, 1 at its skin. out_: away from the middle line, big: how long and how wide, in cells
// The rows they stand in run askew through the food, so that no cut shows them as rows, and none misses all of them
const mat3 ASKEW = mat3(vec3(0.7266, 0.4905, -0.4810), vec3(-0.5774, 0.8142, -0.0420), vec3(0.3710, 0.3082, 0.8759));

float seed_at(vec3 q, vec3 out_, vec2 big, float few, out float which) {
	q = ASKEW * q;
	out_ = ASKEW * out_;
	q.x += 0.37 * floor(q.y) + 0.21 * floor(q.z);
	vec3 c = floor(q);
	vec3 h = luck_at(c);
	which = h.y;
	vec3 d = q - c - 0.5 - (h - 0.5) * (1.0 - 2.0 * big.x);
	out_ = normalize(out_ + (h.zxy - 0.5) * 0.9);
	float off_ = dot(d, out_);
	float slim = big.y * (1.0 - 0.45 * off_ / big.x);                          // a drop, thin where it hung
	return h.x < few ? length(vec2(off_ / big.x, length(d - out_ * off_) / slim)) : 9.0;
}

// One of them lies close to the middle: if all lay around it, their walls would meet there like the spokes of a wheel
const vec3 ROOM[11] = vec3[11](
		vec3(0.09, -0.07, 0.03), vec3(0.72, 0.16, 0.16), vec3(0.22, 0.66, 0.32), vec3(-0.52, 0.52, -0.04), vec3(-0.70, -0.20, 0.24),
		vec3(-0.10, -0.72, 0.18), vec3(0.42, 0.40, -0.56), vec3(-0.26, 0.24, -0.76), vec3(-0.36, -0.44, -0.50), vec3(0.56, -0.44, -0.30), vec3(0.02, -0.12, 0.78));
// Which other rooms each of them has a wall to, one bit for each. tools/art/pomegranate_walls.py picked them: of 3000 cuts through the fruit with all
// walls 480 showed four arms like a cross, with these none does. After a change to ROOM or to the walls run it again
const int WALL[11] = int[11](544, 1536, 1032, 132, 256, 513, 640, 72, 16, 99, 6);

// Red seeds packed in crooked rooms of different sizes, thin pale skins between them
vec3 pomegranate_in(vec3 p, vec2 x, float e, float deep) {
	vec3 spot = floor(p * 1150.0);
	p = spot / 1150.0;
	float speck = speck_of(spot);
	vec3 pith = mix(vec3(0.62, 0.50, 0.29), vec3(0.82, 0.71, 0.47), 0.35 + 0.4 * speck);
	vec3 n = vec3(x, e) + 0.055 * sin(vec3(p.y, p.z, p.x) * 130.0 + vec3(0.0, 1.3, 2.1)) + 0.03 * sin(vec3(p.z, p.x, p.y) * 310.0);
	vec3 d = vec3(9.0);                                                       // the three nearest rooms
	int first = 0;
	int second = 0;
	for (int i = 0; i < 11; i++) {
		float l = length(n - ROOM[i]);
		if (l < d.x) {
			d = vec3(l, d.xy);
			second = first;
			first = i;
		} else if (l < d.y) {
			d = vec3(d.x, l, d.y);
			second = i;
		} else if (l < d.z) {
			d.z = l;
		}
	}
	// Walls grow in from the rind. They end before the middle, and where a third room comes near
	float pale = ((WALL[first] >> second) & 1) == 0 ? -0.024 : 0.056 * smoothstep(0.05, 0.22, d.z - d.x) * (1.0 - smoothstep(0.34, 0.62, deep)) - 0.024;
	float room = min((d.y - d.x) * 0.5 - pale, deep - 0.075 - 0.030 * sin(p.x * 150.0 + p.z * 90.0) * sin(p.y * 170.0));
	vec3 to;
	float which;
	float rim = side_by_side(p / 0.0125, to, which);
	vec3 red = mix(vec3(0.24, 0.010, 0.018), vec3(0.56, 0.028, 0.038), smoothstep(0.02, 0.20, rim) * (0.55 + 0.45 * which));
	red = mix(red, vec3(0.78, 0.13, 0.12), smoothstep(0.11, 0.28, rim) * (0.45 + 0.4 * which));
	red = mix(red, vec3(0.80, 0.40, 0.32), step(length(to - vec3(0.10, -0.12, 0.05)), 0.17) * 0.75);
	red = mix(red, vec3(0.11, 0.003, 0.010), 1.0 - smoothstep(0.012, 0.050, rim));
	vec3 c = mix(pith, red, smoothstep(0.0, 0.020, room));
	return mix(vec3(0.24, 0.016, 0.013), c, smoothstep(0.012, 0.026, deep));
}

// Three rooms full of clear jelly and pale seeds
vec3 tomato_in(vec3 p, vec2 x, float e, float deep, float skin) {
	if (e > 1.13 || (e > 1.0 && dot(x, x) < 0.008)) {
		return vec3(0.10, 0.17, 0.02);                                        // the little leaves on top
	}
	vec3 spot = floor(p * 1400.0);
	p = spot / 1400.0;
	float speck = speck_of(spot);
	float l = length(x);
	float w = atan(x.y, x.x) + 0.10 * sin(p.y * 105.0 + 1.0) + 0.12 * sin(l * 5.0 + p.y * 60.0);
	float rib = abs(fract(w * 0.4774648 + 0.5) - 0.5) * 2.0943951 * l;          // how far from the nearest of three walls
	float core_ = 0.13 + 0.16 * smoothstep(0.25, 0.95, e) + 0.03 * sin(w * 3.0);
	float room = min(min(rib - 0.050 - 0.05 * smoothstep(0.45, 0.8, l), l - core_), deep - 0.155 - 0.02 * sin(w * 6.0 + p.y * 200.0));
	vec3 flesh = mix(vec3(0.56, 0.058, 0.022), vec3(0.74, 0.150, 0.055), 0.35 + 0.3 * speck + 0.35 * smoothstep(0.02, 0.12, deep));
	flesh = mix(flesh, vec3(0.74, 0.30, 0.16), (1.0 - smoothstep(0.02, core_, l)) * 0.75);                         // the pale heart
	flesh = mix(flesh, vec3(0.70, 0.22, 0.11), 0.5 * smoothstep(0.03, 0.0, abs(deep - 0.085)) * step(0.35, fract(w * 7.0)));      // fine veins under the skin
	vec3 jelly = mix(vec3(0.42, 0.060, 0.008), vec3(0.62, 0.18, 0.024), smoothstep(0.0, 0.16, room) * (0.6 + 0.4 * speck));
	float which;
	float s = seed_at(p / 0.0076, vec3(x.x, 0.0, x.y) / max(l, 0.001), vec2(0.44, 0.27), smoothstep(0.86, 0.60, l), which);
	vec3 seed = mix(vec3(0.86, 0.66, 0.34), vec3(0.62, 0.36, 0.13), smoothstep(0.45, 1.0, s) * 0.8 + 0.2 * which);
	jelly = mix(jelly, vec3(0.58, 0.20, 0.045), smoothstep(1.55, 1.1, s) * 0.7);                                   // each in its own drop
	jelly = mix(jelly, seed, step(s, 1.0) * step(0.012, room));
	vec3 c = mix(flesh, jelly, smoothstep(-0.006, 0.014, room));
	return mix(vec3(0.42, 0.030, 0.012), c, smoothstep(0.010, 0.026, skin));
}

// Nine wedges of little drops, thin skins between them
vec3 lemon_in(vec3 p, vec2 x, float e, float deep) {
	vec3 spot = floor(p * 1500.0);
	p = spot / 1500.0;
	float speck = speck_of(spot);
	float l = length(x);
	float w = atan(x.y, x.x) + 0.05 * sin(p.z * 95.0 + 0.6) + 0.02 * sin(p.z * 260.0) + 0.05 * sin(l * 9.0 + p.z * 40.0);   // hardly bent along it: a wall that swings through a long cut makes a cross with the core
	float turn = w * 1.4323945;                                               // which of the nine
	float in_ = fract(turn + 0.5) - 0.5;
	float rib = abs(in_) * 0.6981317 * l;
	float room = min(min(rib - 0.013, l - 0.085 - 0.02 * sin(w * 4.0)), deep - 0.115);
	vec3 white = mix(vec3(0.72, 0.60, 0.33), vec3(0.88, 0.79, 0.55), 0.3 + 0.5 * speck);
	vec3 to;
	float which;
	float rim = side_by_side(vec3(turn * 3.1, l * 3.4 - 1.4 * abs(in_) + 3.0, p.z / 0.0060 + floor(turn + 0.5) * 7.0), to, which);
	vec3 drop = mix(vec3(0.66, 0.43, 0.028), vec3(0.86, 0.66, 0.100), which);
	drop = mix(drop, vec3(0.94, 0.80, 0.30), smoothstep(0.10, 0.30, rim) * 0.55);
	drop = mix(drop * 0.80, drop, smoothstep(0.01, 0.07, rim));
	float wedge = floor(turn + 0.5) + 0.5 * sign(in_);
	vec3 h = luck_at(vec3(floor(turn), 3.0, 8.0));                            // a pip in every second wedge, close to the middle
	vec3 off = vec3((fract(turn) - 0.5) * 0.6981317 * l, l - 0.24, 0.0) * room_size.x;
	off.z = p.z - room_size.z - (h.y - 0.5) * 0.018;
	float pip = length(off / vec3(0.0021, 0.0028, 0.0048));
	drop = mix(drop, mix(vec3(0.86, 0.72, 0.42), vec3(0.55, 0.36, 0.13), smoothstep(0.6, 1.0, pip)), step(pip, 1.0) * step(0.45, h.x));
	vec3 c = mix(white, drop, smoothstep(0.0, 0.016, room));
	return mix(vec3(0.74, 0.44, 0.030), c, smoothstep(0.018, 0.040, deep));
}

// Thick flesh around a nest of threads and seeds
vec3 pumpkin_in(vec3 p, vec2 x, float e, float deep, float skin) {
	if (e > 1.0) {
		return vec3(0.17, 0.13, 0.045);                                       // the stalk
	}
	vec3 spot = floor(p * 1000.0);
	p = spot / 1000.0;
	float speck = speck_of(spot);
	float l = length(x);
	vec2 out_ = x / max(l, 0.001);
	float w = atan(x.y, x.x);
	float nest = length(vec2(l / 0.62, e / 0.66)) + 0.05 * sin(w * 5.0 + p.y * 120.0) + 0.03 * sin(w * 11.0 - p.y * 200.0);      // 1 where the flesh begins
	float grain = sin(w * 90.0 + 3.0 * sin(l * 14.0 + p.y * 90.0)) * sin(p.y * 900.0 + 4.0 * sin(w * 17.0));
	vec3 flesh = mix(vec3(0.66, 0.25, 0.018), vec3(0.86, 0.43, 0.060), smoothstep(0.0, 0.22, deep) * 0.75 + 0.14 * grain + 0.12 * speck);
	flesh = mix(flesh, vec3(0.64, 0.22, 0.014), smoothstep(1.16, 1.0, nest) * 0.7);
	vec3 k = p * 260.0 + 2.2 * sin(p.zxy * 150.0) + 1.3 * sin(p.yzx * 390.0);
	float thread = sin(k.x) * sin(k.y + 0.6) + 0.6 * sin(k.z + k.x * 0.7);                                         // it hangs in clumps, not in lines
	vec3 mess = mix(vec3(0.24, 0.060, 0.006), vec3(0.66, 0.26, 0.022), smoothstep(-0.8, 0.9, thread + 0.5 * speck) * smoothstep(0.05, 0.60, nest));
	float which;
	float s = seed_at(p / 0.0145 + 0.3, vec3(out_.x, 0.0, out_.y), vec2(0.46, 0.27), smoothstep(0.26, 0.45, nest), which);
	vec3 seed = mix(vec3(0.86, 0.70, 0.42), vec3(0.68, 0.46, 0.20), smoothstep(0.55, 0.80, s) * 0.8 + 0.2 * which);
	mess = mix(mess, vec3(0.20, 0.05, 0.006), smoothstep(1.30, 1.05, s) * 0.6);
	mess = mix(mess, seed, step(s, 1.0) * step(nest, 0.96));
	vec3 c = mix(mess, flesh, smoothstep(0.96, 1.01, nest));
	return mix(vec3(0.50, 0.17, 0.012), c, smoothstep(0.006, 0.020, skin));
}

// Pale flesh, greener under the skin, and three soft rooms with a row of seeds on each side
vec3 cucumber_in(vec3 p, vec2 x, float e, float deep) {
	vec3 spot = floor(p * 1700.0);
	p = spot / 1700.0;
	float speck = speck_of(spot);
	float l = length(x);
	float w = atan(x.y, x.x) + 0.12 * sin(p.z * 60.0);
	float rib = abs(fract(w * 0.4774648 + 0.5) - 0.5) * 2.0943951 * l;
	float soft = 0.60 + 0.05 * cos(w * 3.0 + 3.14159);
	float room = min(rib - 0.035, min(soft - l, (deep - 0.22) * 1.2));
	vec3 flesh = mix(vec3(0.50, 0.67, 0.27), vec3(0.64, 0.80, 0.42), 0.4 + 0.35 * speck + 0.25 * smoothstep(0.1, 0.3, deep));
	flesh = mix(flesh, vec3(0.24, 0.45, 0.08), smoothstep(0.17, 0.02, deep) * 0.85);
	flesh = mix(flesh, vec3(0.72, 0.84, 0.50), smoothstep(0.045, 0.0, abs(l - soft - 0.02)) * 0.45);
	vec3 jelly = mix(vec3(0.34, 0.52, 0.14), vec3(0.46, 0.63, 0.23), 0.5 * speck + 0.5 * smoothstep(0.0, 0.2, room));
	float which;
	float s = seed_at(p / 0.0066, vec3(x, 0.0) / max(l, 0.001), vec2(0.45, 0.25), smoothstep(0.14, 0.30, l), which);
	jelly = mix(jelly, vec3(0.27, 0.42, 0.09), smoothstep(1.5, 1.05, s) * 0.8);
	jelly = mix(jelly, mix(vec3(0.84, 0.80, 0.52), vec3(0.66, 0.64, 0.32), smoothstep(0.5, 1.0, s)), step(s, 1.0) * step(0.0, room));
	return mix(mix(flesh, jelly, smoothstep(-0.02, 0.03, room)), vec3(0.10, 0.19, 0.025), smoothstep(0.045, 0.020, deep));
}

vec3 in_rooms(vec3 p, vec2 x, float e, float deep, float skin) {
	if (rooms == 1) {
		return pomegranate_in(p, x, e, deep);
	} else if (rooms == 2) {
		return tomato_in(p, x, e, deep, skin);
	} else if (rooms == 3) {
		return lemon_in(p, x, e, deep);
	} else if (rooms == 4) {
		return pumpkin_in(p, x, e, deep, skin);
	}
	return cucumber_in(p, x, e, deep);
}

// A carrot has a paler core, and fine rays go out from it
vec3 cored(vec3 c, vec2 r, vec3 p) {
	float l = length(r) * (1.0 + 0.05 * sin(atan(r.y, r.x) * 5.0 + p.z * 90.0));
	float ray = 0.5 + 0.5 * sin(atan(r.y, r.x) * 21.0 + 2.0 * sin(l * 9.0));
	c = mix(c * vec3(0.80, 0.60, 0.45), c * vec3(0.92, 0.84, 0.75), ray * smoothstep(0.98, 0.60, l));
	c = mix(c, vec3(0.88, 0.47, 0.090), smoothstep(0.52, 0.45, l) * 0.85);
	return mix(c, vec3(0.93, 0.64, 0.22), smoothstep(0.075, 0.025, abs(l - 0.50)) * 0.75);
}
