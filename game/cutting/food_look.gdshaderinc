// How every food looks, whole, cut, or chopped small (with DICED), see food.gdshader
#include "res://cooking/browning.gdshaderinc"
#include "res://cooking/crust.gdshaderinc"
#ifndef CRUST
#include "res://liquid/wet.gdshaderinc"
#endif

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
uniform vec4 basted = vec4(0.0);        // what a brush left on it: its colour, a: how sweet, that is how much it shines. See Food.set_glaze()
uniform mat3 basted_turn;               // and how thick on which side of its box, as `sides`, brown_from and brown_to
uniform vec3 basted_from = vec3(0.0);
uniform vec3 basted_to = vec3(0.0);
uniform float breaded_cuts = 0.0;       // a knife that came later went through its crust, see cooking/crust.gdshaderinc
uniform float basted_cuts = 0.0;        // a knife that came later went through it: nothing on that cut
uniform vec4 bars_side[2];              // the lines of a grate: a side that lay on it looks this way, w: how dark they are. The numbers come from Food.set_bars()
uniform vec4 bars_way[2];               // and across its bars it goes this way, w: where on it the first one lay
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
#ifndef DICED
varying vec2 coat_;                     // which ring of an onion, and how far across it, see cutting/rings.gd
#endif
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
uniform float bow = 0.0;                // and those are bent, see pan/chips.gd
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
	vec3 me_ = (VERTEX - CUSTOM1.xyz) * petal;
	float bow_ = bow * (0.5 + fract(CUSTOM1.w * 0.6180340));
	NORMAL = normalize(NORMAL / petal + vec3(me_.x, 0.0, me_.z * 0.4) * bow_ * NORMAL.y / petal.y);
	VERTEX = CUSTOM1.xyz + me_ - vec3(0.0, (me_.x * me_.x + 0.4 * me_.z * me_.z) * bow_ * 0.5, 0.0);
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
	coat_ = UV2;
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

// how dark the bars of a grate have burnt their line in here: they lie 20.5 mm apart (grill/grate.gd), and never across each other
float barred(vec3 p, vec3 looks) {
	float m = 0.0;
	for (int k = 0; k < 2; k++) {
		if (bars_side[k].w > 0.0) {
			float off = abs(fract((dot(p, bars_way[k].xyz) + bars_way[k].w) / 0.0205 + 0.5) - 0.5) * 20.5;
			float rough_ = 0.5 * sin(dot(p, vec3(310.0, 170.0, 230.0))) + 0.5 * sin(dot(p, vec3(-190.0, 270.0, 410.0)));
			m = max(m, bars_side[k].w * smoothstep(0.50, 0.80, dot(looks, bars_side[k].xyz)) * (1.0 - smoothstep(2.3, 3.7, off + 0.55 * rough_)));
		}
	}
	return m;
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
#ifndef MEAT
// soft blotches, 0 to 1
float mottle(vec3 q) {
	vec3 i = floor(q);
	vec3 f = smoothstep(0.0, 1.0, q - i);
	vec4 x = i.x + vec4(0.0, 1.0, 0.0, 1.0);
	vec4 y = i.y + vec4(0.0, 0.0, 1.0, 1.0);
	vec4 a = fract(sin(x * 12.9898 + y * 78.233 + i.z * 37.719) * 43758.55);
	vec4 b = fract(sin(x * 12.9898 + y * 78.233 + (i.z + 1.0) * 37.719) * 43758.55);
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}
#endif

#ifdef MEAT
#include "res://meats/meat.gdshaderinc"
#define mottle soft_noise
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

// An onion: which of its coats this is, and how far across that, as the rings of a slice say it themselves (see cutting/rings.gd)
uniform float coats = 0.0;              // 1: it has them
vec2 coat_at(vec3 p) {
	const float[7] EDGES = float[7](0.0, 0.27, 0.42, 0.57, 0.71, 0.85, 1.02);
	vec2 q = lies ? p.xy : p.xz;
	float along = lies ? p.z : p.y;
	float t = clamp((along - ends.x) / (ends.y - ends.x), 0.0, 1.0) * 15.0;
	int i = int(min(t, 14.0));
	vec3 s = mix(spine[i], spine[i + 1], t - float(i));
	float r = length((q - s.xy) / (s.z * wide)) * (1.0 + 0.035 * sin(along * 200.0));
	for (int k = 0; k < 6; k++) {
		if (r < EDGES[k + 1]) {
			return vec2(float(k + 1), (r - EDGES[k]) / (EDGES[k + 1] - EDGES[k]));
		}
	}
	return vec2(6.0, 1.0);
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
	float light_ = mix(0.22 + mix(1.1, 2.8, red) * (l - 0.22), mix(0.62 + 0.38 * one - 0.50 * seam * one, 0.34 + 0.34 * one * one - 0.20 * seam, red) + 0.16 * (speck - 0.5), cut);
	vec3 lean = mix(done_dark, done_light, clamp(light_, 0.0, 1.0));
	lean = mix(lean * clamp(l / 0.60, 0.80, 1.10), raw * vec3(1.00, 1.03, 1.00) + vec3(0.03, 0.02, 0.0), (1.0 - smoothstep(0.40, 0.60, raw.b / max(raw.r, 0.02))) * (1.0 - red));        // the marinade keeps its yellow red
	return mix(lean, vec3(0.66, 0.50, 0.31) * (0.86 + 0.20 * speck), fat * 0.72);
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
#ifdef DICED
	bool cut_ = UV.x < -0.5 || bare > 0.5;                   // a peeled one has no skin here
#else
	bool cut_ = UV.x < -0.5;
#endif
	float fried = 0.0;
	float slick = 1.0;                                       // how much of a sheen lies here
	float juicy = 0.0;                                       // wet with its own juice: it has small lights like a tongue
	vec3 knobs = vec3(0.0);
#if defined(MEAT) && !defined(IN_PAN)
	float red_ = smoothstep(0.30, 0.62, (lean_light.r - lean_light.g) / max(lean_light.r, 0.02)) * cooked * (1.0 - 0.6 * wet);
	c *= mix(1.0, 0.56 + 0.42 * soft_noise(place * 74.0 + 2.0), red_);      // red meat that is done and not browned is grey brown and uneven, and its juice stands on it in pearls
	juicy = max(juicy, 0.60 * red_ * (1.0 - min(over, 1.0)));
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
	if (UV.x < -0.5) {                                              // a steak off the leg: the fire sees the cut, and that is grey long before it is brown
		much = max(much, smoothstep(0.003, 0.060, cuts[int(clamp(UV.y + 0.5, 0.0, 31.0))]));
	}
	c = mix(c, c * vec3(1.05, 0.80, 0.72) + vec3(0.035, 0.012, 0.010), (1.0 - much) * smoothstep(-0.032, -0.004, roast.b - roast.a) * smoothstep(0.004, 0.02, roast.b));      // still pink
#endif
	c = mix(c, mix(c * done_tint, done * (UV.x < -0.5 ? 1.1 : 1.0), browns), much);
#endif
	float ruddy = clamp((c.r - 1.2 * max(c.g, c.b)) / max(c.r, 0.02), 0.0, 1.0);             // red and orange food gets deeper and more orange in water. Paler it would be pink, and look like ham
	c = mix(c, mix(mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * over_lift, over_pale) * over_tint, c * vec3(0.98, 1.08, 0.58) + vec3(0.0, 0.055, 0.0) * c.r, smoothstep(0.15, 0.45, ruddy)), over);
#if defined(DICED) && defined(IN_PAN) && !defined(MEAT)
	float pulp_ = ruddy * (1.0 - step(0.01, fibres)) * (1.0 - smoothstep(0.02, 0.25, browns * dot(brown_from + brown_to, vec3(0.1667))));
	if (pulp_ > 0.05) {                                      // chopped tomato, red pepper: each piece has its own red, its flesh is paler inside and wet
		float soft_ = mottle(place * 260.0 + number);
		c *= mix(1.0, 0.74 + 0.42 * fract(number * 0.6180340), pulp_);
		c = mix(c, c * vec3(1.10, 1.75, 1.60) + vec3(0.040, 0.030, 0.012), pulp_ * (cut_ ? 0.60 * smoothstep(0.35, 0.75, soft_) * (1.0 - smoothstep(0.35, 0.95, UV.y)) : 0.0));
		juicy = max(juicy, 0.75 * pulp_);
	}
#endif
	float bubble = 0.0;                                      // where its skin has lifted off
	if (dot(abs(nature), vec4(1.0)) > 0.01) {
		vec3 spot = place * 300.0;
		if (nature.x > 0.0) {                                // glassy: one sees into it, so it is darker and deeper than raw, and it shines
			float far_ = smoothstep(0.0012, 0.0036, length(fwidth(place))) * wet;      // from afar its rings are finer than the picture, and would be a crowd of dots
			vec3 thin_ = mix(vec3(0.90, 0.78, 0.47), vec3(0.80, 0.68, 0.37), wet);       // where a coat is thin it is pale and catches the light
			vec3 deep_ = mix(vec3(0.57, 0.41, 0.155), vec3(0.60, 0.44, 0.175), wet);      // where it is thick one looks into pale gold. In a soup there is light from all sides, no dark pan under it
			float pale_ = smoothstep(0.50, 0.86, line_);
			pale_ = mix(pale_, 0.62, 0.45 + 0.13 * wet);                                              // its rings are soft steps, not printed lines
			vec3 lean_ = vec3(0.0);
#ifndef DICED
			vec2 ring_ = coat_.x > 0.5 ? coat_ : (coats > 0.0 && cut_ ? coat_at(place) : vec2(0.0));
			if (ring_.x > 0.5) {
				float mid_ = 4.0 * ring_.y * (1.0 - ring_.y);
				pale_ = 0.95 - (0.45 + 0.45 * fract(ring_.x * 0.618)) * smoothstep(0.10, 0.85, mid_);
				if (coat_.x > 0.5) {
					lean_ = normalize(place - slump_at - slump.xyz * dot(place - slump_at, slump.xyz) + vec3(0.00001)) * (ring_.y - 0.5) * 1.5;
				}
			}
#endif
#if defined(DICED) && defined(IN_PAN)
			pale_ = mix(0.10 + 0.35 * fract(number * 0.6180340), 1.0, smoothstep(0.35, 1.0, UV.y));      // pale along its thin edge
#endif
			pale_ += 0.40 * (mottle(place * 130.0) - 0.5);
			c = mix(c, cut_ ? mix(deep_, thin_, clamp(mix(pale_, 0.75, far_ * 0.3), 0.0, 1.0)) : c * mix(vec3(1.02, 0.80, 0.72), vec3(0.90, 0.74, 0.40), wet) + mix(vec3(0.110, 0.055, 0.030), vec3(0.085, 0.050, 0.010), wet), nature.x * (cut_ ? 0.86 + 0.08 * wet : 0.75));
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(lean_, 0.0)).xyz * nature.x);
			juicy = max(juicy, 0.85 * nature.x);
			shine = max(shine, 0.75 * nature.x);
		}
		if (nature.w > 0.0) {                                // wilted: dark, wet, lying on itself
			float white_ = smoothstep(0.30, 0.62, c.b / max(c.g, 0.02)) * smoothstep(0.12, 0.40, c.g);      // the pale part of a cabbage turns glassy, not greener
			c = mix(c, c * mix(mix(vec3(0.50, 0.66, 0.34), vec3(0.72, 0.82, 0.45), smoothstep(0.1, 0.5, c.g)), vec3(0.74, 0.75, 0.66), white_), nature.w);
			shine = max(shine, 0.60 * nature.w);
		}
		if (UV.x > -0.5 && nature.y > 0.0) {                 // blisters: pale thin skin over nothing, with wrinkles between them
			vec3 w = place * 150.0 + 1.3 * sin(place.zxy * 130.0);
			float lump_ = (sin(w.x) * sin(w.y + 1.1) + sin(w.y * 1.3) * sin(w.z + 0.6) + sin(w.z * 0.9) * sin(w.x * 1.2 + 2.0)) / 1.8;
			bubble = smoothstep(0.12, 0.62, lump_) * nature.y;
			float crease_ = mottle(vec3(place.xz * 300.0, place.y * 95.0) + 4.0);           // fine creases along it. Round every blister they would be the lines on a map
			if (lies) {
				crease_ = mottle(vec3(place.xy * 300.0, place.z * 95.0) + 4.0);
			}
			float fold = smoothstep(0.62, 0.86, crease_) * (1.0 - bubble) * nature.y;
			c = mix(c, c * vec3(0.74, 0.66, 0.50), nature.y * 0.55);
			c = mix(c, mix(c, vec3(0.62, 0.50, 0.30), 0.45), bubble * 0.40);
			c *= 1.0 - 0.40 * fold;
			vec3 bend = vec3(cos(w.x) * sin(w.y + 1.1), cos(w.y) * sin(w.z), cos(w.z) * sin(w.x)) * nature.y;
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bend, 0.0)).xyz * 0.30);
			shine = max(shine, 0.45 * nature.y);
		}
		if (UV.x > -0.5 && nature.z > 0.0) {                 // it has torn from top to bottom: the skin is as thin as paper and rolls back along each tear, under it lies wet flesh
			vec2 level_ = lies ? place.xy : place.xz;
			float along_ = lies ? place.z : place.y;
			float round_ = max(length(level_), 0.001);
			float turn_ = atan(level_.y, level_.x);
			float t_ = (along_ - ends.x) / max(ends.y - ends.x, 0.001);
			float in_ = -1.0;                                // metres: how deep in a tear, below 0 how far from one
			vec2 to_ = vec2(0.0);                            // which way the nearest tear is, around it and along it
			for (int i = 0; i < 5; i++) {                        // five, and all askew: nothing here may look like a cross
				float s_ = fract(float(i) * 0.6180340 + 0.13);
				float mid_ = mix(0.30, 0.70, fract(s_ * 5.3));
				float reach_ = mix(0.16, 0.42, fract(s_ * 9.7));
				float bent = float(i) * 1.2566 + 0.9 * s_ + (t_ - mid_) * (s_ - 0.5) * 2.6 + 0.10 * sin(along_ * 310.0 + s_ * 20.0) + 0.05 * sin(along_ * 790.0 + s_ * 50.0);
				float d_ = turn_ - bent;
				d_ = (d_ - TAU * round(d_ / TAU)) * round_;
				float gape_ = mix(0.0022, 0.0078, s_) * nature.z * sqrt(max(0.0, 1.0 - pow((t_ - mid_) / (reach_ * (0.5 + 0.5 * nature.z)), 2.0))) - 0.0006;
				float deep_ = gape_ - abs(d_);
				if (deep_ > in_) {
					in_ = deep_;
					to_ = vec2(-sign(d_), 0.0);
				}
			}
			float open_ = smoothstep(-0.0001, 0.0003, in_);
			float roll_ = (1.0 - open_) * smoothstep(-0.0026, -0.0010, in_) * nature.z;      // the roll along its edge
			float shade_ = open_ * (1.0 - smoothstep(0.0, 0.0016, in_));                    // and its shadow on the flesh
			vec3 about_ = lies ? vec3(-level_.y, level_.x, 0.0) / round_ : vec3(-level_.y, 0.0, level_.x) / round_;
			float vein = sin(turn_ * 31.0 + 2.0 * sin(along_ * 160.0)) * 0.5 + 0.5;
			float soft_ = sin(place.x * 260.0 + 1.5 * sin(place.y * 210.0)) * sin(place.y * 240.0 + 1.3 * sin(place.z * 190.0));
			vec3 flesh_ = mix(vec3(0.60, 0.085, 0.022), vec3(0.74, 0.20, 0.070), 0.35 + 0.30 * vein + 0.22 * soft_);
			c = mix(c, c * vec3(0.96, 0.84, 0.78), nature.z * 0.6);                            // cooked skin is duller and more orange than raw
			c = mix(c, c * vec3(1.12, 1.30, 1.25) + vec3(0.030, 0.012, 0.006), roll_ * smoothstep(-0.0018, -0.0010, in_));
			c = mix(c, c * 0.62, roll_ * smoothstep(-0.0018, -0.0026, in_));
			c = mix(c, flesh_ * (1.0 - 0.48 * shade_), open_);
			vec3 wrinkle = vec3(soft_, sin(place.x * 420.0 + 2.0 * sin(place.z * 330.0)), sin(place.z * 390.0 + 2.0 * sin(place.y * 300.0))) * 0.10 * nature.z;
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(about_ * to_.x * roll_ * mix(-0.9, 0.9, smoothstep(-0.0026, -0.0008, in_)) + wrinkle, 0.0)).xyz);
			shine = max(shine, mix(0.75, 1.0, open_) * nature.z);
			juicy = max(juicy, mix(0.45, 1.0, open_) * nature.z);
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
		vec3 spot = floor(place * 800.0);                     // a chip browns in specks, and first on its ridges
		float blotch = 1.0;
		b += 0.22 * (smoothstep(0.3, 1.0, UV.y) - 0.35) * step(UV.x, -0.5) * smoothstep(0.05, 0.30, b);
		float grain = fract(sin(dot(spot, vec3(12.99, 78.23, 37.72))) * 43758.55) * 0.55 + dot(c, vec3(0.3, 0.5, 0.2)) * 0.45;
#else
		vec3 spot = floor(place * 1000.0) / 1000.0;           // it browns in blotches and specks, a cube on its edges first, a skin blackens in blisters
		vec3 w = spot * vec3(330.0, 350.0, 310.0) + 1.7 * sin(spot.zxy * vec3(210.0, 190.0, 230.0));
#ifdef MEAT
		vec3 run_ = spot * fibre_axes;                        // large and small, never a pattern. The ridges between its fibres first, lean meat before fat
		float large_ = soft_noise(spot * 52.0 + 3.0);
		float ridge_ = soft_noise(run_ * vec3(560.0, 560.0, 90.0));
		float blotch = 0.95 * (0.50 * large_ + 0.27 * soft_noise(spot * 170.0) + 0.23 * ridge_ - 0.5) + 0.26 * (0.20 - dot(c, vec3(0.3, 0.5, 0.2)));
#else
		float fine_ = mottle(spot * 420.0);
		float blotch = 1.15 * (0.44 * mottle(spot * 62.0 + 3.0) + 0.34 * mottle(spot * 165.0) + 0.22 * fine_ - 0.5);      // an even gold that is darker here and there, never spots
#endif
		vec3 e = abs((place - middle - box_mid) * sides) / box_half;
		float rim = smoothstep(0.55, 1.0, max(min(e.x, e.y), min(max(e.x, e.y), e.z)));      // edges first
#ifdef MEAT
		vec3 hill = vec3(0.0);
		if (UV.x > -0.5) {                                    // and however it is shaped, its edge is round: that shows how near the next side is, a little below this one
			vec3 up_ = normalize(way);
			vec3 a_ = normalize(cross(up_, abs(up_.y) < 0.8 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
			vec3 b_ = cross(up_, a_);
			vec3 in_ = place - up_ * 0.0065;
			float mid_ = deep_at(in_).a;
			rim = 1.0 - smoothstep(0.25, 0.92, mid_ / 0.0065);
			hill = -(a_ * (deep_at(in_ + a_ * 0.003).a - mid_) + b_ * (deep_at(in_ + b_ * 0.003).a - mid_)) / 0.003 * rim;
		}
#else
		rim *= step(UV.x, -0.5);
		rim = max(rim, smoothstep(0.62, 1.0, length(e - e * dot(abs(normalize(way)), vec3(0.34)))) * step(UV.x, -0.5) * 0.55);
#endif
#ifdef MEAT
		vec3 most = max(brown_from, brown_to);                // sliced after it was seared: a line of crust goes round the slice
		b = max(b, max(most.x, max(most.y, most.z)) * (1.0 - smoothstep(0.0004, 0.0022, under_skin)) * step(UV.x, -0.5));
#endif
		float tight = UV.x > -0.5 ? max(-nature.y, 0.0) : 0.0;                             // a bird's skin: an even gold, glassy, with small blisters
		b += (blotch * (UV.x < -0.5 ? 0.45 : 0.75 - 0.35 * tight) + 0.30 * rim) * smoothstep(0.03, 0.40, b);
		b += bubble * 0.55 * smoothstep(0.10, 0.50, b);       // what stands up gets black first
		float grain = fract(sin(dot(spot, vec3(6235.2, 37550.4, 18105.6))) * 43758.55);
		grain = grain * 0.45 + dot(c, vec3(0.3, 0.5, 0.2)) * 0.55;
		float bar_ = barred(place, normalize(way));
		b = mix(b, max(b, 0.94), bar_);
#endif
#if defined(MEAT) && !defined(IN_PAN)
		float seared_ = smoothstep(0.10, 0.48, b);            // one crust over lean and fat: its marbling only shows through, it isn't drawn on top
		c = mix(c, mix(done_dark, done_light, 0.05 + 0.45 * ridge_), 0.64 * seared_);
		slick = mix(1.0, 0.25 + 2.3 * smoothstep(0.44, 0.74, 0.55 * soft_noise(place * 125.0 + 9.0) + 0.45 * ridge_), seared_);      // fat and juice stand on it in patches
#endif
		c = browned(c, b, grain);
#ifdef IN_PAN
		float ash_ = smoothstep(0.60, 0.95, grain) * 0.5;
#elif defined(MEAT)
		float ash_ = smoothstep(0.50, 0.85, ridge_) * (0.4 + 0.6 * large_);
#else
		float ash_ = smoothstep(0.48, 0.80, fine_) * (0.25 + 0.75 * smoothstep(-0.10, 0.12, blotch));
#endif
		c += vec3(0.115, 0.095, 0.080) * smoothstep(0.90, 1.12, b) * ash_ * (0.5 + grain);      // coal is grey on what stands up
		shine = max(shine * (1.0 - smoothstep(0.05, 0.4, b)), glaze(b, wet) * 0.8);
#ifndef CRUST
		fried = smoothstep(0.06, 0.30, b) * (1.0 - smoothstep(0.90, 1.15, b)) * (1.0 - bubble * 0.5);      // fat glistens on its knobs
#ifdef MEAT
		knobs = vec3(large_ - soft_noise(spot * 52.0 + vec3(3.25, 3.0, 3.0)), ridge_ - soft_noise(run_ * vec3(560.0, 560.0, 90.0) + vec3(0.35, 0.0, 0.0)), large_ - soft_noise(spot * 52.0 + vec3(3.0, 3.0, 3.25)));
		c *= 1.0 + 0.50 * (ridge_ - 0.5) * smoothstep(0.10, 0.45, b);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(hill, 0.0)).xyz * 0.55);
#endif
#endif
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
		b = mix(b, max(b, 0.94), barred(place, normalize(way)));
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
	float breaded_here = 0.0;
	if (breaded.a > 0.0 && (UV.x > -0.5 || UV.y < breaded_cuts + 0.5)) {
#ifdef CRUST
		float b_ = UV.x < -0.5 ? cuts[int(clamp(UV.y + 0.5, 0.0, 31.0))] : roast.r;
#else
		vec3 to_side = normalize(way) * sides;
		float b_ = seared ? dot(to_side * to_side, mix(brown_from, brown_to, step(vec3(0.0), to_side))) : 0.0;
#endif
		vec3 bump_;
		float gleams_;
		vec4 crust_ = crust_look(place, b_, bump_, gleams_);
		breaded_here = crust_.a;
		c = mix(c, crust_.rgb, breaded_here);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bump_, 0.0)).xyz);
		shine = mix(shine, gleams_, breaded_here);
#ifndef CRUST
		fried *= 1.0 - 0.75 * breaded_here;
		juicy *= 1.0 - breaded_here;
		knobs *= 1.0 - breaded_here;
#endif
	}
	float sticky = 0.0;
	if (dot(basted_from + basted_to, vec3(1.0)) > 0.001) {      // brushed on: in strokes, thick here and thin there, and it darkens with what is under it
#ifdef CRUST
		bool on_it = UV.x < -0.5 && UV.y < basted_cuts + 0.5;     // its skin has places for that
		float tanned = UV.x < -0.5 ? cuts[int(clamp(UV.y + 0.5, 0.0, 31.0))] : 0.0;
#else
		bool on_it = UV.x > -0.5 || UV.y < basted_cuts + 0.5;
		vec3 t_ = normalize(way) * sides;
		float tanned = seared ? dot(t_ * t_, mix(brown_from, brown_to, step(vec3(0.0), t_))) : 0.0;
#endif
		vec3 o_ = normalize(way) * basted_turn;
		float much_ = on_it ? dot(o_ * o_, mix(basted_from, basted_to, step(vec3(0.0), o_))) : 0.0;
		if (much_ > 0.01) {
			vec3 p_ = floor(place * 620.0) / 620.0 * basted_turn;
			float run_ = 0.5 + 0.5 * sin(p_.x * 190.0 + 2.0 * sin(p_.z * 90.0) + 1.3 * sin(p_.y * 130.0)) * sin(p_.z * 170.0 + 1.7 * sin(p_.x * 110.0) + 1.1 * sin(p_.y * 150.0));
			float hair_ = 0.5 + 0.5 * sin(p_.x * 1500.0 + 3.0 * sin(p_.z * 140.0) + p_.y * 900.0);      // the hairs of the brush
			float lies_ = smoothstep(0.10, 0.34, much_ + 0.30 * (run_ - 0.5) + 0.10 * (hair_ - 0.5)) * (0.62 + 0.30 * run_ + 0.08 * hair_) * mix(0.72, 1.0, smoothstep(0.3, 0.9, much_));
			float dark_ = 1.0 - 0.62 * smoothstep(0.55, 1.10, tanned);
			float film_ = 0.70 + 0.55 * run_ + 0.22 * (hair_ - 0.5);             // where it is thin one sees through it, where it is thick it is nearly black
			c = mix(c, basted.rgb * mix(1.35, 0.72, clamp(film_ - 0.5, 0.0, 1.0)) * (0.80 + 1.1 * dot(c, vec3(0.3, 0.5, 0.2))) * dark_, lies_ * 0.88);
			sticky = lies_ * (0.60 + 0.40 * basted.a) * (1.0 - smoothstep(0.95, 1.2, tanned));
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(cos(p_.zxy * vec3(310.0, 270.0, 350.0) + 2.0 * sin(p_.yzx * 160.0)), 0.0)).xyz * 0.10 * lies_);
			shine = max(shine, sticky);
		}
	}
	c = mix(c, coat.rgb * (0.7 + 0.6 * dot(c, vec3(0.3, 0.5, 0.2))), coat.a);
	if (dust.a > 0.0) {
		vec3 crumb = floor(place * 900.0);
		float much = dust.a * smoothstep(-0.45, 0.55, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
		float one = fract(sin(dot(crumb, vec3(12.989, 78.233, 37.719))) * 43758.55);
		float mound_ = 0.5 + 0.5 * sin(place.x * 410.0 + 2.0 * sin(place.z * 370.0)) * sin(place.y * 390.0 + place.z * 330.0);
		float there = step(one * 0.75 + mound_ * 0.35, much * 0.80);      // never all of it: a carpet is no seasoning
		float kind_ = fract(one * 31.7);                     // it isn't all one powder: a few grains are dark, a few are pale
		vec3 grain_ = mix(dust.rgb, kind_ < 0.5 ? dust.rgb * 0.30 : mix(dust.rgb, vec3(0.62, 0.50, 0.30), 0.6), step(0.80, abs(kind_ - 0.5) * 2.0));
		c = mix(c, grain_ * (0.65 + 0.6 * fract(one * 7.7)) * mix(0.36, 1.0, smoothstep(0.012, 0.100, dot(c, vec3(0.3, 0.5, 0.2)))), there * 0.92);      // roasted along with what it lies on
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
		c = mix(c, mix(c * vec3(1.9, 2.5, 1.2) + vec3(0.010, 0.030, 0.0), c * vec3(1.18, 1.36, 1.00), smoothstep(0.10, 0.26, c.g)), leafy);      // a cabbage is pale enough as it is
	}
	EMISSION = (c * vec3(1.0, 0.88, 0.70) + 0.03) * 0.34 * lit;
	EMISSION += c * vec3(1.0, 0.84, 0.58) * 0.10 * max(nature.x, 0.0) * (1.0 - smoothstep(0.3, 0.8, dot(brown_from + brown_to, vec3(0.1667))));      // light goes through what is glassy: no dark walls between its rings
#ifndef CRUST
	fried = max(max(fried, juicy), sticky * 0.9);
	if (fried > 0.02) {                                      // small lights on hot fat, where a bump looks the right way
		vec3 w = place * 640.0 + 2.1 * sin(place.zxy * 270.0);
		knobs = knobs * 1.5 + 0.13 * vec3(cos(w.x) * sin(w.y + 0.8), cos(w.y) * sin(w.z + 2.1), cos(w.z) * sin(w.x + 1.3));
		vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL + mat3(MODEL_MATRIX) * knobs * fried);
		NORMAL = normalize(mat3(VIEW_MATRIX) * n);
		float gleam = mirror(n, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), 1.0).y;
		float drops = 0.0;                                   // each light is a drop of fat of its own, large and small ones. Cut out of the bumps they would look like worms
		for (int i = 0; i < 2; i++) {
			vec3 q = place * (i == 0 ? 230.0 : 430.0) + float(i) * 7.3;
			vec3 h = fract(sin(vec3(dot(floor(q), vec3(127.1, 311.7, 74.7)), dot(floor(q), vec3(269.5, 183.3, 246.1)), dot(floor(q), vec3(113.5, 271.9, 124.6)))) * 43758.55);
			float big = mix(0.14, 0.34, h.x * h.y) * (0.6 + 0.4 * gleam);
			drops = max(drops, smoothstep(big, big * 0.2, length(fract(q) - 0.28 - 0.44 * h)) * step(h.z, 0.02 + 0.55 * gleam * gleam));
		}
		EMISSION += (vec3(1.0, 0.70, 0.36) * drops * (0.06 + 0.50 * gleam) + vec3(1.0, 0.58, 0.24) * gleam * gleam * 0.14 * slick) * fried * clamp(n.y * 1.5, 0.0, 1.0);
	}
#endif
	ALBEDO = c * mix(vec3(1.0), mix(vec3(0.82), vec3(0.96, 0.91, 0.82), browns * smoothstep(0.22, 0.52, dot(c, vec3(0.3, 0.5, 0.2)))), wet);      // pale meat in a broth turns golden, not grey
#ifdef CRUST
	EMISSION += c * vec3(2.3, 1.0, 0.36) * fire * smoothstep(0.1 - fire_round, 0.9, dot((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, fire_way));       // the embers light it from below, a camp fire from its side
#endif
	SPECULAR = 0.5 * shine * (1.0 - 0.7 * max(browns, smoothstep(0.15, 0.45, ruddy)));           // meat: a broad white shine on a slab makes it look pale pink like ham, and that must never be in here
	ROUGHNESS = 0.42 - 0.20 * sticky;                        // small sharp lights, a broad one looks like grey fat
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
	SPECULAR = max(SPECULAR, sticky * 0.55);                 // sauce is dark enough to shine as much as it likes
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
