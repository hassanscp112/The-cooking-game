// How every food looks, whole, cut, or chopped small (with DICED), see food.gdshader
#include "res://cooking/browning.gdshaderinc"

uniform sampler2D paint : source_color, filter_nearest, repeat_disable;     // upper half: skin. Below left: the inside
#ifdef CRUST
uniform vec4 sheet = vec4(0.0, 0.0, 1.0, 1.0);          // an animal has one picture for all its parts: where on it this one's is
#define PAINT(uv) texture(paint, sheet.xy + (uv) * sheet.zw)
#else
#define PAINT(uv) texture(paint, uv)
#endif
uniform vec3 spine[16];                 // the middle of the food and its width, from one end to the other
uniform vec2 ends = vec2(0.0, 1.0);
uniform vec2 wide = vec2(1.0);          // not round: wider this way, flatter that way
uniform bool lies = false;              // the spine runs along Z, not up
uniform bool profile = false;           // the inside is a picture of the middle, by distance from the axis and height
uniform float leaf = 9.0;               // green stalk from here on
uniform float dots = 128.0;             // how wide the picture of the inside is
uniform float in_width = 1.0;              // a picture that others share the width of: so much of it is this one's
uniform float juice = 0.3;
uniform int rooms = 0;                  // what is inside is not a picture but built in all three directions, so a cut looks right whichever way it goes:
                                        // 1 pomegranate, 2 tomato, 3 lemon, 4 pumpkin, 5 cucumber. 6: a carrot, its picture with a core. See rooms.gdshaderinc
uniform vec3 room_size = vec3(1.0);     // for these: its radius, half its length, and where along the spine its middle is
uniform float tall = 1.28;              // profile: how many times larger it is than its picture says
uniform bool peeled = false;            // out of its paper, like a clove of garlic: its own skin is below right on the picture, five times round

uniform vec4 bone_from = vec4(0.0);     // a bone runs through it from here, w: its radius, 0: there is none. In a cut it is always one round spot
uniform vec3 bone_to = vec3(0.0);

uniform vec3 middle = vec3(0.0);        // this piece's own zero point in the whole food
uniform float cooked = 0.0;             // 0 raw .. 1 done
uniform vec3 done_tint : source_color = vec3(0.86, 0.72, 0.46);
uniform float browns = 0.0;             // 0: done is a deeper raw colour .. 1: the raw colour is gone, dark and light parts get their own
uniform vec3 done_dark : source_color = vec3(0.36, 0.22, 0.14);
uniform vec3 done_light : source_color = vec3(0.80, 0.66, 0.50);
uniform float fibres = 0.0;             // cooked meat: bundles of fibres with dark seams between them. 1: beef and lamb, there the fat stays pale. Less: chicken, no fat
uniform float over = 0.0;               // 0: just done .. 1: cooked far too long
uniform vec3 over_tint : source_color = vec3(0.97, 0.95, 0.90);
uniform float over_pale = 0.45;         // how much of its colour is gone by then
uniform float over_lift = 1.12;         // and how light the rest is
uniform bool seared = false;            // it has been in a pan or over a fire: each side of its box is as brown as it got there
uniform mat3 sides = mat3(1.0);         // how that box lies in it
uniform vec3 brown_to = vec3(0.0);      // the sides that look along the box's axes
uniform vec3 brown_from = vec3(0.0);    // and the other three
uniform bool chars = false;             // its skin has a picture of its own for when it is burnt black, for the same places as `paint`. a: how wet
uniform sampler2D burnt : source_color, filter_nearest, repeat_disable;
uniform float sinks = 0.0;              // and then it falls in, metres: from above and from its sides, what it lies on stays
uniform vec3 box_mid = vec3(0.0);       // the middle of that box, from this piece's own zero
uniform vec3 box_half = vec3(1.0);
uniform float shrink = 1.0;             // its water has gone: so much smaller
uniform vec4 coat : source_color = vec4(0.0);      // a sauce that sticks to it, and how much
uniform vec4 nature = vec4(0.0);        // what cooking did to it besides its colour, see Nature.look(): x glassy, y blistered (below 0: a bird's skin, tight and crisp), z its skin has torn, w wilted
uniform float wet = 0.0;
uniform float leafy = 0.0;              // 1: leaves that swim in a soup
uniform float gloss = 0.0;              // how much its skin shines, dry
uniform vec4 dust = vec4(0.0);          // sumac, pepper: its colour, a: how thick it lies on whatever looks up
uniform vec3 warmth = vec3(0.40, 0.205, 0.085);                                // light in the shade. The night's own is blue, and blue fat looks like tin
// a cut that is being made: everything above the blade's edge gives way to its side
uniform vec4 blade = vec4(0.0);         // normal of the cut, pointing to this piece's side; w: where the cut is
uniform vec4 edge = vec4(0.0);          // the way up from the edge; w: how high the edge is
uniform float gape = 0.0;               // metres for every metre above the edge
uniform float gape_most = 0.004;
uniform float limp = 0.0;               // a thin sheet folds over to the blade's side while it is cut: radians for every metre above the edge
uniform float hang = 0.0;               // it hangs over something with its middle: how much it bends, one over metres. Less than 0: its ends stand up
uniform vec4 across = vec4(0.0);        // w: where that middle is, along edge.xyz
// one half of a leg whose bone is taken out: it rolls to its side behind the blade
uniform float rolls = 0.0;              // how far at most, radians
uniform float roll_at = 0.0;            // where along Z the blade is; it goes towards -Z
uniform vec3 roll_on = vec3(0.0);       // the bone runs through here
uniform vec3 roll_way = vec3(0.0, 0.0, 1.0);        // and that way
uniform vec2 roll_far = vec2(0.05, 0.07);           // how far to the side, and how long behind the blade it takes

uniform float lit = 0.0;                // what you aim at catches light
uniform vec4 mark = vec4(0.0);          // where the next cut will go: normal, and where along it

varying vec3 place;
varying vec3 way;
#ifdef LOAF
uniform sampler2D dough_paint : source_color, filter_linear_mipmap, repeat_enable;
#define DOUGH_PAINT dough_paint
#include "res://dough/dough.gdshaderinc"
#include "res://dough/crust_look.gdshaderinc"
#include "res://dough/crumb_look.gdshaderinc"
#endif
#ifdef CRUST
#include "res://animals/crust.gdshaderinc"
#endif

#ifdef DICED
// Chopped smaller: many chips in one mesh, see Dice. UV2.x is the row a chip belongs to, CUSTOM0 where it was in the slice
const int ROWS = 64;
uniform vec4 heart[ROWS];               // middle of each row, in the slice
uniform vec4 to_p[ROWS];                // where that is now, and how the row is turned
uniform vec4 to_q[ROWS];
uniform vec4 from_p[ROWS];              // and where it comes from
uniform vec4 from_q[ROWS];
uniform float way_there = 1.0;          // 0: still there .. 1: all have arrived
uniform float hop = 0.0;                // how high they jump on the way
uniform float rain = 0.0;               // seconds since the first knock, if they fall out of something, see Knocking. 0: they don't
uniform mat3 grown = mat3(1.0);         // back from the shape it was pressed into to the one it grew in
uniform vec3 core = vec3(0.0);          // the middle of all chips
uniform float apart = 0.0;              // 0: they lie together .. 1: each has gone its own way
uniform float far = 0.05;               // how far, metres
uniform float rows = 64.0;              // how many there are
uniform vec4 wall = vec4(0.0, 0.0, 9.0, 0.0);      // inside this circle: x and z in the world, how wide. w: how much they bob
varying vec3 own;                       // in the space of the whole thing
uniform vec4 flesh : source_color = vec4(0.0);      // fried in a pan (see pan/chips.gd): so small, a picture of its inside is only noise. One clear colour instead, and how much of it
uniform float bare = 0.0;               // 1: it was peeled, no scraps of dry skin in the pan
uniform vec3 petal = vec3(1.0);         // an onion comes apart in thin layers, that is no cube
varying flat float number;

// skin: 1 where it is the outside of the vegetable
vec3 chip_colour(vec3 c, float skin, float one) {
	c = mix(c, flesh.rgb * (0.94 + 0.26 * fract(one * 0.6180340)) * mix(0.82, 1.10, smoothstep(0.10, 0.45, flesh.g)), flesh.a * mix(1.0, bare, skin));
	return c;
}

vec3 turned(vec4 q, vec3 v) {
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

void chip(inout vec3 v, inout vec3 n, mat4 model, int r) {
	float k = fract(float(r) * 0.6180340);
	float t = smoothstep(0.0, 1.0, clamp(way_there * 1.5 - k * 0.5, 0.0, 1.0));
	vec4 q = from_q[r];
	q = normalize(mix(q, to_q[r] * (dot(q, to_q[r]) < 0.0 ? -1.0 : 1.0), t));
	vec3 at = mix(from_p[r].xyz, to_p[r].xyz, t);
	mat3 m = mat3(normalize(model[0].xyz), normalize(model[1].xyz), normalize(model[2].xyz));
	vec3 off = m * (at - core);                             // from here on as it is in the world
	off.y += hop * 4.0 * t * (1.0 - t) * (0.6 + 0.8 * k);
	if (rain > 0.0) {                                       // four knocks, and each time a quarter of them comes down
		float s = (rain - 0.17 * float(r % 4) - 0.10 * k) / 0.17;
		float down = clamp(s, 0.0, 1.0);
		float up = clamp((s - 1.0) * 0.9, 0.0, 1.0);        // and jumps once more
		vec3 a = m * (from_p[r].xyz - core);
		vec3 z = m * (to_p[r].xyz - core);
		off = mix(a, z, vec3(down, down * down, down));
		off.y += 0.022 * up * (1.0 - up) * (0.5 + 1.5 * k);
		q = normalize(mix(from_q[r], to_q[r] * (dot(from_q[r], to_q[r]) < 0.0 ? -1.0 : 1.0), down));
		v = mix(heart[r].xyz, v, step(0.0, s));             // until then nobody sees it
	}
	if (apart > 0.0) {
		float a = float(r) * 2.3999632 + k * 0.8 + wall.w * sin(TIME * 0.23 + k * 40.0) * 0.35;
		float w = sqrt((float(r) + 0.5) / rows) * far * (0.85 + 0.3 * fract(k * 7.3));
		vec3 goal = vec3(cos(a) * w, off.y * 0.25, sin(a) * w);
		vec3 mid = (model * vec4(core, 1.0)).xyz;
		vec2 p = mid.xz + goal.xz - wall.xy;
		float most = max(wall.z - heart[r].w - 0.002, 0.001);
		p *= min(1.0, most / max(length(p), 0.0001)) * (length(p) > most ? 0.75 + 0.25 * k : 1.0);
		goal.xz = p + wall.xy - mid.xz;
		goal.y += wall.w * 0.0022 * sin(TIME * (1.3 + k) + k * 50.0);
		off = mix(off, goal, apart);
	}
	v = core + off * m + turned(q, v - heart[r].xyz);
	n = turned(q, n);
}
#ifdef IN_PAN
#include "res://pan/chips.gdshaderinc"
#endif
#endif

#ifndef DICED
#include "res://cutting/soft.gdshaderinc"
#endif

void vertex() {
#ifdef DICED
	place = grown * CUSTOM0.xyz + middle;
	VERTEX = CUSTOM1.xyz + (VERTEX - CUSTOM1.xyz) * petal;
#ifdef IN_PAN
	chip_in_pan(VERTEX, NORMAL, MODEL_MATRIX, int(UV2.x + 0.5), CUSTOM1);
	luck = luck_of(CUSTOM1.w);
	number = floor(CUSTOM1.w + 0.5);
#else
	chip(VERTEX, NORMAL, MODEL_MATRIX, int(UV2.x + 0.5));
	number = floor(CUSTOM1.w + 0.5);
#endif
	own = VERTEX;
#else
	place = VERTEX + middle;
#endif
	way = NORMAL;
#ifndef DICED
	soften(VERTEX, NORMAL, MODEL_MATRIX, UV2.x, nature.w);
#endif
	VERTEX *= 1.0 - 0.05 * over;                            // soft and slumped: its edges are not straight any more
	VERTEX += (sin(place.yzx * 260.0 + place.zxy * 170.0) + 0.6 * sin(place.zxy * 610.0)) * 0.0011 * over;
	if (sinks > 0.0) {
		float soft = seared ? smoothstep(3.6, 5.4, dot(brown_to + brown_from, vec3(1.0))) : float(!chars);
		float down = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
		float dent = 0.62 + 0.38 * sin(place.z * 88.0 + 2.0 * sin(place.x * 90.0)) * sin(atan(place.y - 0.036, place.x) * 3.0 + place.z * 40.0);
		VERTEX -= NORMAL * sinks * soft * dent * smoothstep(-0.75, 0.55, down);
	}
	if (gape != 0.0) {
		float up = max(dot(place, edge.xyz) - edge.w, 0.0);
		VERTEX += blade.xyz * min(up * gape, gape_most);
	}
	if (limp != 0.0) {                                      // it winds round a circle that gets smaller the deeper the blade is
		float up = max(dot(place, edge.xyz) - edge.w, 0.0);
		float off = dot(place, blade.xyz) - blade.w;
		float a = up * limp;
		VERTEX += edge.xyz * (sin(a) / limp - off * sin(a) - up) + blade.xyz * ((1.0 - cos(a)) / limp + off * cos(a) - off);
		vec2 n = vec2(dot(NORMAL, edge.xyz), dot(NORMAL, blade.xyz));
		NORMAL += edge.xyz * (n.x * cos(a) - n.y * sin(a) - n.x) + blade.xyz * (n.x * sin(a) + n.y * cos(a) - n.y);
	}
	if (rolls != 0.0) {
		float t = smoothstep(0.0, 1.0, (place.z - roll_at) / roll_far.y);
		float a = rolls * t;
		vec3 v = place - roll_on;
		VERTEX += v * (cos(a) - 1.0) + cross(roll_way, v) * sin(a) + roll_way * dot(roll_way, v) * (1.0 - cos(a)) - vec3(sign(rolls) * roll_far.x * t, 0.0, 0.0);
		NORMAL = NORMAL * cos(a) + cross(roll_way, NORMAL) * sin(a) + roll_way * dot(roll_way, NORMAL) * (1.0 - cos(a));
	}
	if (hang != 0.0) {
		float up = dot(place, edge.xyz) - across.w;
		float a = up * hang;
		VERTEX += blade.xyz * 0.5 * a * up - edge.xyz * a * a * up / 6.0;
		NORMAL = normalize(NORMAL + blade.xyz * a * dot(NORMAL, edge.xyz) - edge.xyz * a * dot(NORMAL, blade.xyz));
	}
}

#ifdef YOLK
// Half a boiled egg: white all round, and the yolk sets from its edge inwards, see noodles/boiled_egg.gdshader
uniform float yolk = 0.0168;            // metres, half of it
uniform float firm = 0.3;               // 0: it still runs .. 1: set right through

float yolk_t(vec3 p) {
	vec3 q = p - vec3(0.0008, 0.0010, -0.0022);
	return (length(q * vec3(1.0, 1.0, 0.93)) + 0.0004 * sin(p.x * 420.0 + p.z * 300.0) + 0.0003 * sin(p.y * 510.0 - p.z * 260.0)) / yolk;
}

float yolk_soft(vec3 p) {
	float t = yolk_t(p);
	return (1.0 - smoothstep(1.0 - firm * 1.15 - 0.10, 1.0 - firm * 1.15 + 0.12, t)) * step(t, 1.0);
}

vec3 egg_inside(vec3 p) {
	float t = yolk_t(p);
	vec3 spot = floor(p * 900.0);
	float grain = fract(sin(dot(spot, vec3(12.99, 78.23, 37.72))) * 43758.55);
	vec3 white = mix(vec3(0.660, 0.653, 0.622), vec3(0.720, 0.713, 0.685), smoothstep(1.0, 1.5, t));      // cooler than it is: every light here is a flame
	vec3 set = mix(vec3(0.74, 0.49, 0.12), vec3(0.82, 0.59, 0.20), grain);
	vec3 jam = mix(vec3(0.66, 0.285, 0.012), vec3(0.75, 0.375, 0.030), smoothstep(0.0, 0.9, t));
	vec3 y = mix(set, jam, yolk_soft(p));
	y = mix(y, vec3(0.36, 0.36, 0.22), smoothstep(0.90, 0.99, t) * over * 0.8);      // boiled for ever: a grey edge
	return mix(y, white, smoothstep(0.985, 1.015, t));
}
#endif

#include "res://cutting/rooms.gdshaderinc"
#ifdef MEAT
#include "res://meats/meat.gdshaderinc"
#endif

vec3 inside(vec3 p) {
#ifdef YOLK
	return egg_inside(p);
#endif
	vec2 q = lies ? p.xy : p.xz;
	float along = lies ? p.z : p.y;
	float t = clamp((along - ends.x) / (ends.y - ends.x), 0.0, 1.0) * 15.0;
	int i = int(min(t, 14.0));
	vec3 s = mix(spine[i], spine[i + 1], t - float(i));
	vec2 r = (q - s.xy) / (s.z * wide);
	if (rooms > 0 && rooms < 6) {
		vec2 x = (q - s.xy) / room_size.x;
		float e = (along - room_size.z) / room_size.y;
		float side = (1.0 - length(r)) * s.z / room_size.x;                    // how far to the skin sideways, and up or down
		float top = max(sqrt(max(1.0 - dot(x, x), 0.0)) - abs(e), 0.0) * room_size.y / room_size.x;
		return in_rooms(p, x, e, side * top / max(length(vec2(side, top)), 0.0001), side);
	}
	vec2 at;
	if (profile) {
		at = vec2(length(r), clamp((0.062 - p.y / tall) / 0.064, 0.0, 1.0)) * 0.98 + 0.01;
		at *= dots;
	} else {
		r *= 1.0 + 0.035 * sin(along * 200.0) + 0.02 * sin(along * 480.0 + 1.0);       // nothing grows perfectly straight
		at = clamp(r / 1.06 * 0.5 + 0.5, 0.01, 0.99) * dots;
	}
	vec3 c = PAINT((at * vec2(in_width, 1.0) + vec2(0.0, 128.0)) / 256.0).rgb;
	return rooms == 6 ? cored(c, r, p) : c;
}

// Beef that is done. raw: its raw colour here, that tells lean from fat; cut: a cut face, there you see the ends of its bundles
vec3 beef_done(vec3 p, vec3 raw, float cut) {
	float l = dot(raw, vec3(0.45, 0.35, 0.20));
	float red = step(0.95, fibres);
	float fat = smoothstep(0.31, 0.48, raw.b / max(raw.r, 0.02)) * smoothstep(0.15, 0.30, l) * red;       // by its colour: a light place in the lean is no fat
	vec3 q = floor(p * 1300.0) / 1300.0;
	vec2 w = lies ? q.xy : q.xz;
	float along = lies ? q.z : q.y;
	w += 0.0026 * vec2(sin(w.y * 95.0 + along * 40.0), sin(w.x * 80.0 + along * 30.0)) + 0.0006 * sin(w.yx * 420.0);
	w = vec2(w.x + 0.45 * w.y, w.y - 0.45 * w.x) / mix(vec2(0.0150, 0.0040), vec2(0.0125, 0.0024), red);           // longer than thick, all lying the same way
	vec2 base = floor(w);
	float a = 9.0;
	float b = 9.0;
	float one = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 c = base + vec2(float(i % 3), float(i / 3)) - 1.0;
		vec2 h = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.55);
		float d = length(c + 0.15 + 0.7 * h - w);
		if (d < a) {
			b = a;
			a = d;
			one = h.x;
		} else if (d < b) {
			b = d;
		}
	}
	float seam = 1.0 - smoothstep(0.04, 0.26, b - a);
	float speck = fract(sin(dot(q, vec3(12989.0, 78233.0, 37719.0))) * 43.758);
	float light_ = mix(0.22 + mix(1.1, 2.8, red) * (l - 0.22), mix(0.62 + 0.38 * one - 0.50 * seam * one, 0.16 + 0.66 * one * one - 0.34 * seam, red) + 0.14 * (speck - 0.5), cut);
	vec3 lean = mix(done_dark, done_light, clamp(light_, 0.0, 1.0));
	lean = mix(lean * clamp(l / 0.60, 0.80, 1.10), raw * vec3(1.00, 1.03, 1.00) + vec3(0.03, 0.02, 0.0), (1.0 - smoothstep(0.40, 0.60, raw.b / max(raw.r, 0.02))) * (1.0 - red));        // the marinade keeps its yellow red
	return mix(lean, vec3(0.70, 0.60, 0.43) * (0.90 + 0.14 * speck), fat * 0.96);
}

void fragment() {
	vec3 c;
	float shine = wet;
#ifdef MEAT
	shine = max(shine, UV.x < -0.5 ? juice : gloss);
	float under_skin;
	c = meat_look(place, normalize(way), UV, cooked, over, shine, under_skin);
#elif defined(LOAF)
	vec3 skin_way = normalize(way);
	if (UV.x < -0.5) {
		c = bread_inside(place, shine);
	} else {
		c = bread_skin(place, skin_way, shine, wet);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(skin_way - normalize(way), 0.0)).xyz);
		c *= rounded((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	}
#else
	if (UV.x < -0.5) {
		c = lies && place.z > leaf ? PAINT(vec2(0.62, 0.62)).rgb * 1.3 : inside(place);
		shine = max(shine, juice);
#ifdef YOLK
		shine = max(shine, yolk_soft(place) * 0.45);
#endif
	} else {
		c = PAINT(peeled ? vec2(0.512 + 0.476 * fract(UV.x * 5.0), 0.512 + 0.948 * UV.y) : UV).rgb;
		shine = max(shine, peeled ? 0.35 : gloss);
#ifdef YOLK
		c *= vec3(0.96, 0.98, 1.06);
#endif
	}
#endif
#ifdef DICED
	c = chip_colour(c, step(-0.5, UV.x), number);
#endif
	float line_ = dot(c, vec3(0.3, 0.5, 0.2));               // how it was painted, before the fire: an onion keeps its rings
#ifndef MEAT
	vec3 done = mix(done_dark, done_light, smoothstep(0.02, 0.70, dot(c, vec3(0.45, 0.35, 0.20))));
	if (fibres > 0.0) {
		done = mix(done, beef_done(place, c, UV.x < -0.5 ? 1.0 : 0.0), fibres);
		done *= mix(vec3(1.0), vec3(0.92, 0.74, 0.50), step(-0.5, UV.x) * step(0.85, fibres) * step(fibres, 0.95));      // the skin round a leg of chicken is golden, its meat is pale
	}
	float much = cooked;
	if (seared && browns > 0.0) {                            // raw meat and fish lose their raw colour where they touch the iron, long before they are done inside
		vec3 q = normalize(way) * sides;
		much = max(much, browns * smoothstep(0.010, 0.075, dot(q * q, mix(brown_from, brown_to, step(vec3(0.0), q)))));
	}
#ifdef CRUST
	float glazed;
	float raw = dot(c, vec3(0.3, 0.5, 0.2));                        // how it was painted: fat pale, meat dark, and all its specks
	vec4 roast = crust_at(place, UV.x > -0.5, glazed);              // a part of an animal is done from its skin inwards
	much = max(much, smoothstep(-0.012, 0.010, roast.b - roast.a) * smoothstep(0.0, 0.006, roast.b));
	c = mix(c, c * vec3(1.05, 0.80, 0.72) + vec3(0.035, 0.012, 0.010), (1.0 - much) * smoothstep(-0.032, -0.004, roast.b - roast.a) * smoothstep(0.004, 0.02, roast.b));      // still pink
#endif
	c = mix(c, mix(c * done_tint, done * (UV.x < -0.5 ? 1.1 : 1.0), browns), much);
#endif
	c = mix(c, mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * over_lift, over_pale) * over_tint, over);
	float bubble = 0.0;                                      // where its skin has lifted off
	if (dot(abs(nature), vec4(1.0)) > 0.01) {
		vec3 spot = place * 300.0;
		if (nature.x > 0.0) {                                // glassy: one sees into it, so it is darker and deeper than raw, and it shines
			float far_ = smoothstep(0.0012, 0.0036, length(fwidth(place))) * wet;      // from afar its rings are finer than the picture, and would be a crowd of dots
			vec3 seam_ = mix(vec3(0.46, 0.27, 0.11), vec3(0.50, 0.20, 0.26), wet);       // in a soup there is light from all sides, no dark pan under it
			c = mix(c, mix(seam_, mix(vec3(0.88, 0.76, 0.44), vec3(0.84, 0.76, 0.54), wet), mix(smoothstep(mix(0.46, 0.50, wet), mix(0.80, 0.84, wet), line_), 0.80, far_ * 0.7)), nature.x * (UV.x < -0.5 ? 0.80 + 0.12 * wet : 0.45));
			shine = max(shine, 0.75 * nature.x);
		}
		if (nature.w > 0.0) {                                // wilted: dark, wet, lying on itself
			c = mix(c, c * mix(vec3(0.50, 0.66, 0.34), vec3(0.72, 0.82, 0.45), smoothstep(0.1, 0.5, c.g)), nature.w);
			shine = max(shine, 0.60 * nature.w);
		}
		if (UV.x > -0.5 && nature.y > 0.0) {                 // blisters: pale thin skin over nothing, with wrinkles between them
			vec3 w = place * 150.0 + 1.3 * sin(place.zxy * 130.0);
			float lump_ = (sin(w.x) * sin(w.y + 1.1) + sin(w.y * 1.3) * sin(w.z + 0.6) + sin(w.z * 0.9) * sin(w.x * 1.2 + 2.0)) / 1.8;
			bubble = smoothstep(0.12, 0.62, lump_) * nature.y;
			float fold = smoothstep(0.16, 0.0, abs(lump_ + 0.05)) * nature.y;
			c = mix(c, c * vec3(0.74, 0.66, 0.50), nature.y * 0.55);
			c = mix(c, mix(c, vec3(0.62, 0.50, 0.30), 0.45), bubble * 0.55);
			c *= 1.0 - 0.45 * fold;
			vec3 bend = vec3(cos(w.x) * sin(w.y + 1.1), cos(w.y) * sin(w.z), cos(w.z) * sin(w.x)) * nature.y;
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bend, 0.0)).xyz * 0.30);
			shine = max(shine, 0.45 * nature.y);
		}
		if (UV.x > -0.5 && nature.z > 0.0) {                 // it has torn: under the tears the flesh, and the skin curls back along them
			vec3 w = place * 62.0 + vec3(0.9 * sin(place.y * 90.0), 0.7 * sin(place.z * 75.0), 0.9 * sin(place.x * 84.0));
			float tear = abs(sin(w.x + 0.6 * w.y) + 0.8 * sin(w.z - 0.5 * w.y + 1.7)) - 0.34 * nature.z;
			float open_ = 1.0 - smoothstep(-0.03, 0.02, tear);
			float curl_ = (1.0 - smoothstep(0.02, 0.22, tear)) * (1.0 - open_) * nature.z;
			vec3 flesh_ = vec3(0.60, 0.135, 0.045) * (0.80 + 0.5 * fract(sin(dot(floor(spot * 3.0), vec3(12.99, 78.23, 37.72))) * 43758.55));
			c = mix(c, flesh_, open_);
			c = mix(c, c * vec3(0.55, 0.42, 0.42), curl_);
			shine = max(shine, open_ * 0.8);
		}
	}
	if (bone_from.w > 0.0 && UV.x < -0.5) {
		vec3 run = bone_to - bone_from.xyz;
		float off = length(place - bone_from.xyz - run * clamp(dot(place - bone_from.xyz, run) / dot(run, run), 0.0, 1.0)) / bone_from.w;
		vec3 hard = mix(vec3(0.21, 0.075, 0.035), vec3(0.62, 0.50, 0.30), smoothstep(0.42, 0.60, off));       // marrow, and the pale ring around it
		c = mix(mix(hard, hard * 0.55, smoothstep(0.84, 0.98, off)), c, step(1.0, off));
		shine = mix(0.3, shine, step(1.0, off));
	}
	if (seared) {
		vec3 q = normalize(way) * sides;                      // seen from its box
		vec3 much = q * q;
		float b = dot(much, mix(brown_from, brown_to, step(vec3(0.0), q)));
#ifdef IN_PAN
		b = mix(b, dot(brown_from + brown_to, vec3(1.0 / 6.0)), 0.4 * apart) * mix(1.0, luck, apart);
		vec3 spot = floor(place * 260.0);                     // a chip browns in specks, and first on its ridges
		float blotch = 1.0;
		float grain = fract(sin(dot(spot, vec3(12.99, 78.23, 37.72))) * 43758.55) * 0.55 + dot(c, vec3(0.3, 0.5, 0.2)) * 0.45;
#else
		vec3 spot = floor(place * 480.0) / 480.0;             // it browns in blotches and specks, a cube on its edges first, a skin blackens in blisters
		vec3 w = spot * vec3(330.0, 350.0, 310.0) + 1.7 * sin(spot.zxy * vec3(210.0, 190.0, 230.0));
#ifdef MEAT
		float blotch = 0.75 * (0.60 * soft_noise(spot * 64.0 + 3.0) + 0.28 * soft_noise(spot * 185.0) + 0.12 * soft_noise(spot * 430.0) - 0.5) + 0.35 * (0.20 - dot(c, vec3(0.3, 0.5, 0.2)));      // large and small, never a pattern. Lean meat before fat
#else
		float blotch = 0.18 * (sin(w.x) + sin(w.y + 1.0) + sin(w.z + 2.0));
#endif
		vec3 e = abs((place - middle - box_mid) * sides) / box_half;
		float rim = UV.x < -0.5 ? smoothstep(0.55, 1.0, max(min(e.x, e.y), min(max(e.x, e.y), e.z))) : 0.0;
#ifdef MEAT
		vec3 most = max(brown_from, brown_to);                // sliced after it was seared: a line of crust goes round the slice
		b = max(b, max(most.x, max(most.y, most.z)) * (1.0 - smoothstep(0.0004, 0.0022, under_skin)) * step(UV.x, -0.5));
#endif
		float tight = UV.x > -0.5 ? max(-nature.y, 0.0) : 0.0;                             // a bird's skin: an even gold, glassy, with small blisters
		b += (blotch * (UV.x < -0.5 ? 0.45 : 0.75 - 0.35 * tight) + 0.22 * rim) * smoothstep(0.03, 0.40, b);
		b += bubble * 0.55 * smoothstep(0.10, 0.50, b);       // what stands up gets black first
		float grain = fract(sin(dot(spot, vec3(6235.2, 37550.4, 18105.6))) * 43758.55);
		grain = grain * 0.45 + dot(c, vec3(0.3, 0.5, 0.2)) * 0.55;
#endif
		c = browned(c, b, grain);
		c += vec3(0.150, 0.120, 0.100) * smoothstep(0.90, 1.10, b) * (1.0 - smoothstep(0.0, 0.22, abs(blotch))) * (0.3 + 1.4 * grain);     // coal is grey where it cracks
		shine = max(shine * (1.0 - smoothstep(0.05, 0.4, b)), glaze(b, wet) * 0.8);
#ifndef IN_PAN
		tight *= smoothstep(0.08, 0.36, b);
		if (tight > 0.0) {
			vec3 v = place * 520.0 + 2.2 * sin(place.zxy * 310.0);
			vec3 rough_ = vec3(cos(v.x) * sin(v.y + 0.8), cos(v.y) * sin(v.z + 2.1), cos(v.z) * sin(v.x + 1.3));
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(rough_, 0.0)).xyz * 0.20 * tight);
			shine = max(shine, 0.62 * tight * (1.0 - smoothstep(0.80, 1.05, b)) * (0.6 + 0.4 * grain));
		}
#endif
		if (chars && UV.x > -0.5) {
			vec4 coal = texture(burnt, UV);
			float all = smoothstep(0.62, 0.92, b + 0.25 * (dot(coal.rgb, vec3(0.5)) - 0.1));
			c = mix(c, coal.rgb, all);
			shine = max(shine, coal.a * all);
		}
	}
#ifdef CRUST
	float crisp = 0.0;
	if (roast.b > 0.0) {
		vec3 spot = floor(place * 480.0) / 480.0;
		vec3 w = spot * vec3(210.0, 260.0, 190.0) + 2.6 * sin(spot.zxy * vec3(71.0, 58.0, 83.0)) + 1.3 * sin(spot.yzx * vec3(233.0, 197.0, 251.0));
		float blotch = 0.10 * (sin(w.x) + sin(w.y + 1.0) + sin(w.z + 2.0)) + 0.5 * (0.42 - dot(c, vec3(0.3, 0.5, 0.2)));      // lean meat first, then the fat
		vec3 m = spot * 31.0 + 1.7 * sin(spot.zxy * 47.0);
		float patch = sin(m.x) * sin(m.y + 0.7) + 0.6 * sin(m.z * 1.7 + m.x);                // and here it ran down in more fat than there
		float grain = fract(sin(dot(spot, vec3(6235.2, 37550.4, 18105.6))) * 43758.55) * 0.45 + dot(c, vec3(0.3, 0.5, 0.2)) * 0.55;
		float b = roast.r * (1.0 - smoothstep(0.0005, 0.0045, roast.a));
		if (UV.x < -0.5) {
			b = max(b, cuts[int(clamp(UV.y + 0.5, 0.0, 31.0))]);
		}
		float skin = UV.x < -0.5 ? 0.0 : smoothstep(0.10, 0.40, b);
		float melts = UV.x < -0.5 ? 0.0 : much * (1.0 - smoothstep(0.22, 0.50, b));       // done outside and not brown yet: the fat turns glassy and runs, the first gold comes in patches
		c *= mix(1.0, clamp(0.60 + raw * 0.80, 0.84, 1.24), melts);
		b += (blotch * 0.36 + 0.045 * patch) * smoothstep(0.03, 0.40, b);                 // an even gold with darker places. More of it, and the skin is dark scales
		b += melts * (0.10 + 0.10 * smoothstep(-1.3, 1.5, patch + blotch * 2.5));
		c = browned(c, b, grain);
		c += vec3(0.050, 0.043, 0.038) * smoothstep(0.92, 1.12, b) * (1.0 - smoothstep(0.0, 0.40, abs(blotch))) * (0.3 + 1.4 * grain);
		vec3 rough = cos(w) * vec3(0.8, 1.0, 0.9);                                          // blistered skin: each blister has its own small light
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(rough, 0.0)).xyz * 0.12 * max(skin, melts * 1.3));
		crisp = max(skin, melts * 0.85) * (1.0 - smoothstep(0.75, 1.0, b)) * (0.55 + 0.45 * grain);
		shine = max(shine * (1.0 - smoothstep(0.05, 0.4, b)), glaze(b, roast.g * 0.4) * (UV.x < -0.5 ? 0.4 : 1.0));
	}
#endif
#ifdef CRUST
	if (glazed > 0.0 && UV.x > -0.5) {                       // honey, sauce: it darkens with the skin under it, and lies thick here and thin there
		vec4 what = texelFetch(crust, ivec2(0, 8), 0);
		vec3 q = floor(place * 480.0) / 480.0;
		float run = 0.5 + 0.5 * sin(q.x * 190.0 + 2.0 * sin(q.z * 90.0)) * sin(q.z * 170.0 + 1.7 * sin(q.x * 110.0));
		float thick_ = glazed * (0.62 + 0.38 * run);
		vec3 own_ = what.rgb * what.rgb;
		float dark = 1.0 - 0.80 * smoothstep(0.2, 0.95, roast.r);
		c = mix(c, own_ * (0.55 + 1.1 * dot(c, vec3(0.3, 0.5, 0.2))) * dark, thick_ * mix(0.80, 0.55, what.a));
		shine = max(shine, thick_ * (0.45 + 0.55 * what.a) * (1.0 - smoothstep(0.9, 1.15, roast.r)));
		crisp = max(crisp, thick_ * what.a * (1.0 - smoothstep(0.9, 1.15, roast.r)));
	}
#endif
	c = mix(c, coat.rgb * (0.7 + 0.6 * dot(c, vec3(0.3, 0.5, 0.2))), coat.a);
	if (dust.a > 0.0) {
		vec3 crumb = floor(place * 900.0);
		float much = dust.a * smoothstep(-0.45, 0.55, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
		float one = fract(sin(dot(crumb, vec3(12.989, 78.233, 37.719))) * 43758.55);
		float mound_ = 0.5 + 0.5 * sin(place.x * 410.0 + 2.0 * sin(place.z * 370.0)) * sin(place.y * 390.0 + place.z * 330.0);
		float there = step(one * 0.75 + mound_ * 0.35, much * 1.12);
		c = mix(c, dust.rgb * (0.65 + 0.6 * fract(one * 7.7)), there * 0.92);
		shine *= 1.0 - 0.8 * there;
	}
	if (dot(mark.xyz, mark.xyz) > 0.1) {
#ifdef DICED
		float off = dot(own, mark.xyz) - mark.w;
#else
		float off = dot(place, mark.xyz) - mark.w;
#endif
		float line = 1.0 - smoothstep(0.75, 1.35, abs(off) / max(fwidth(off), 0.0002));      // a dot or two of the picture wide, near or far
		c = mix(c, vec3(1.0, 0.90, 0.68), line * 0.8);
	}
#ifndef LOAF
#ifndef CRUST
#ifndef YOLK
	c *= 1.0 - 0.28 * smoothstep(0.45, 0.80, dot(c, vec3(0.3, 0.5, 0.2)));      // pale insides held up to a lantern must not turn to neon yellow
#endif
#endif
#endif
	if (leafy > 0.0) {                                       // leaves in a soup are so small that half of them is ink line: what is left has to be green
		c = mix(c, c * vec3(1.9, 2.5, 1.2) + vec3(0.010, 0.030, 0.0), leafy);
	}
	EMISSION = (c * vec3(1.0, 0.88, 0.70) + 0.03) * 0.34 * lit;
	ALBEDO = c * mix(vec3(1.0), mix(vec3(0.82), vec3(0.96, 0.91, 0.82), browns * smoothstep(0.22, 0.52, dot(c, vec3(0.3, 0.5, 0.2)))), wet);      // pale meat in a broth turns golden, not grey
#ifdef CRUST
	EMISSION += c * vec3(2.3, 1.0, 0.36) * fire * smoothstep(0.1 - fire_round, 0.9, dot((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, fire_way));       // the embers light it from below, a camp fire from its side
#endif
	SPECULAR = 0.5 * shine * (1.0 - 0.7 * browns);           // meat: a broad white shine on a slab makes it look pale pink like ham, and that must never be in here
	ROUGHNESS = 0.42;
#ifdef LOAF
	SPECULAR = shine;                                        // as the dough it was, see dough/shaped.gdshader
	ROUGHNESS = 0.50;
	if (burns > 0.0) {
		vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 face = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		EMISSION += c * oven_glow(at, face, TIME) + vec3(1.0, 0.66, 0.34) * oven_glint(at, face, CAMERA_POSITION_WORLD) * shine * 0.6;
		ALBEDO = by_the_fire(ALBEDO);
	}
#endif
#ifdef CRUST
	SPECULAR = max(SPECULAR, crisp);                         // crisp skin that drips with fat may shine as much as it likes
	ROUGHNESS = mix(0.42, 0.30, crisp);
#endif
#ifdef IN_PAN
	IRRADIANCE = vec4(warmth * vec3(1.45, 1.55, 1.7), 1.0);      // they shade each other less than a big piece does
#elif !defined(LOAF)
	IRRADIANCE = vec4(warmth, 1.0);
#endif
#ifdef YOLK
	IRRADIANCE = vec4(warmth * vec3(1.15, 1.75, 2.9), 1.0);   // brown light in the shade made a clean egg look like clay
#endif
}
