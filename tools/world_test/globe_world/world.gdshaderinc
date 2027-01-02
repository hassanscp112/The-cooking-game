// The shape of the whole test world, the same for the ground, the sea and the trees. All of it is a function of the place, so nothing has to arrive before one can see it.
#include "res://lands/planet.gdshaderinc"
#include "res://look/as_written.gdshaderinc"
uniform sampler2D base_map : filter_nearest, repeat_disable;
uniform sampler2D high_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D high_b : filter_linear_mipmap, repeat_enable;
uniform sampler2D high_c : filter_linear_mipmap, repeat_enable;
uniform sampler2D steep_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D steep_b : filter_linear_mipmap, repeat_enable;
uniform sampler2D steep_c : filter_linear_mipmap, repeat_enable;
uniform sampler2D colour_map : filter_linear, repeat_enable;
uniform ivec2 zero_cell;                                       // where the engine's zero lies: in cells of the map, and the rest
uniform vec2 zero_rest;
uniform ivec2 zero_eight;                                      // the same in steps of 8 m, for the trees
uniform vec3 zero_in_a;                                        // and in parts of each pattern
uniform vec2 zero_in_b;
uniform vec2 zero_in_c;
uniform vec3 eye;                                              // who all this is drawn for. Not the camera: a test may move one without the other
uniform float high;                                            // how high that is over the ground
uniform float deep_wood = 0.0;                                 // 1: all dry land is one deep wood (forest/)
uniform vec4 clearing = vec4(0.0);                             // but for this round place: where, how wide, 0
uniform float smooth_ = 1.0;                                   // 0: as games did it until now, everything changes at once
uniform vec3 sun_way = vec3(0.4, 0.5, 0.3);
uniform vec3 air = vec3(0.0);                                  // haze: how thick (1 / m), how high it lies (m), 0
uniform vec3 near_sky = vec3(0.74, 0.77, 0.76);
uniform vec3 top_sky = vec3(0.30, 0.46, 0.62);
uniform vec3 by_sun = vec3(0.98, 0.84, 0.62);

const float CELL = 146.484375;
const vec3 WIDE = vec3(7500.0, 1500.0, 300.0);
const vec3 AMP = vec3(150.0, 34.0, 5.0);

float away(vec2 p) {
	return length(vec3(p - eye.xz, high));
}

/// 16 cells of the map, softly. r height, g how wild, b above this it is white, a wood; and how the height rises
vec4 base(vec2 p, out vec2 rise) {
	vec2 u = zero_rest + p / CELL - 0.5;
	ivec2 c = ivec2(floor(u));
	vec2 f = u - vec2(c);
	vec4 x = vec4((1.0 - f.x) * (1.0 - f.x) * (1.0 - f.x), 3.0 * f.x * f.x * f.x - 6.0 * f.x * f.x + 4.0, -3.0 * f.x * f.x * f.x + 3.0 * f.x * f.x + 3.0 * f.x + 1.0, f.x * f.x * f.x) / 6.0;
	vec4 y = vec4((1.0 - f.y) * (1.0 - f.y) * (1.0 - f.y), 3.0 * f.y * f.y * f.y - 6.0 * f.y * f.y + 4.0, -3.0 * f.y * f.y * f.y + 3.0 * f.y * f.y + 3.0 * f.y + 1.0, f.y * f.y * f.y) / 6.0;
	vec4 dx = vec4(-0.5 * (1.0 - f.x) * (1.0 - f.x), 1.5 * f.x * f.x - 2.0 * f.x, -1.5 * f.x * f.x + f.x + 0.5, 0.5 * f.x * f.x);
	vec4 dy = vec4(-0.5 * (1.0 - f.y) * (1.0 - f.y), 1.5 * f.y * f.y - 2.0 * f.y, -1.5 * f.y * f.y + f.y + 0.5, 0.5 * f.y * f.y);
	vec4 o = vec4(0.0);
	rise = vec2(0.0);
	for (int j = 0; j < 4; j++) {
		vec4 row = vec4(0.0);
		float along = 0.0;
		for (int i = 0; i < 4; i++) {
			ivec2 q = zero_cell + c + ivec2(i - 1, j - 1);
			q.x = (q.x % 2048 + 2048) % 2048;
			q.y = clamp(q.y, 0, 1023);
			vec4 v = texelFetch(base_map, q, 0);
			row += v * x[i];
			along += v.r * dx[i];
		}
		o += row * y[j];
		rise += vec2(along * y[j], row.r * dy[j]);
	}
	rise /= CELL;
	o.a = max(o.a, deep_wood);
	return o;
}

/// how wild the patterns are here: little near the coast, so that there are coasts and not a thousand ponds
vec3 wild(vec4 b) {
	return AMP * (0.05 + b.g) * mix(0.10, 1.0, smoothstep(4.0, 40.0, abs(b.r)));
}

float pattern(vec2 p, vec4 b, vec3 lod) {
	float k = clamp(b.g * 1.8, 0.0, 1.0);
	vec3 m = vec3(0.0);
	m.x = mix(textureLod(high_a, zero_in_a.xy + p / WIDE.x, lod.x).g, textureLod(high_a, zero_in_a.xy + p / WIDE.x, lod.x).r, k);
	m.y = mix(textureLod(high_b, zero_in_b + p / WIDE.y, lod.y).g, textureLod(high_b, zero_in_b + p / WIDE.y, lod.y).r, k);
	m.z = textureLod(high_c, zero_in_c + p / WIDE.z, lod.z).g;
	return dot(m, wild(b));
}

/// lods of the three patterns for dots of `wide` metres
vec3 lods(float wide) {
	return max(log2(wide * 1024.0 / WIDE), vec3(0.0));
}

float height_at(vec2 p, float wide, out vec4 b, out vec2 rise) {
	b = base(p, rise);
	return b.r + pattern(p, b, lods(wide));
}

/// how steep the patterns are, for the light
vec2 steep(vec2 p, vec4 b, float wide) {
	float k = clamp(b.g * 1.8, 0.0, 1.0);
	vec3 l = lods(wide);
	vec3 w = wild(b) * 1024.0 / WIDE;
	vec4 a_ = textureLod(steep_a, zero_in_a.xy + p / WIDE.x, l.x);
	vec4 b_ = textureLod(steep_b, zero_in_b + p / WIDE.y, l.y);
	vec4 c_ = textureLod(steep_c, zero_in_c + p / WIDE.z, l.z);
	return mix(a_.ba, a_.rg, k) * w.x + mix(b_.ba, b_.rg, k) * w.y + c_.ba * w.z;
}

vec4 colour(vec2 p) {
	return textureLod(colour_map, (vec2(zero_cell) + zero_rest + p / CELL) / vec2(2048.0, 1024.0), 0.0);
}

/// trees of each rank end at their own distance, one after the other: of 16 trees twelve within 700 m, three within 1500 and the last within 3000
float ends(float rank, float luck) {
	return rank < 0.5 ? mix(1500.0, 3000.0, luck) : rank < 1.5 ? mix(720.0, 1450.0, luck) : mix(300.0, 690.0, luck);
}

/// the roof of the deep wood: how far the ground has risen into the crowns. Under them nobody sees it, and it reaches their tops where their pictures begin to go
float roofed(vec2 p, float d) {
	return deep_wood * smoothstep(200.0, 850.0, d) * smoothstep(clearing.z, clearing.z + 30.0, distance(p, clearing.xy));
}

/// 0 before a, 1 from b on; or all at once at b
float goes(float a, float b, float d) {
	return smooth_ > 0.5 ? smoothstep(a, b, d) : step(b, d);
}

/// how much of the wood has become part of the ground at this distance
float as_ground(float d) {
	return smoothstep(350.0, 2600.0, d);
}

/// what lies behind everything when one looks this way: far land fades into just this, so no edge can show
vec3 sky_colour(vec3 way) {
	float up = max(way.y, 0.0);
	float s = max(dot(way, normalize(sun_way)), 0.0);
	vec3 c = mix(near_sky, top_sky, 1.0 - exp(-up * 4.5));
	return c + (by_sun - c) * (0.42 * pow(s, 5.0) * exp(-up * 3.0) + 0.25 * pow(s, 40.0));
}

/// how much air lies between: thinner high up
float hazy(vec3 from, vec3 to) {
	float d = distance(from, to);
	float a = from.y / air.y, b = to.y / air.y;
	float mean_ = abs(a - b) < 0.01 ? exp(-max(a, -0.5)) : (exp(-max(a, -0.5)) - exp(-max(b, -0.5))) / (b - a);
	return 1.0 - exp(-d * air.x * clamp(mean_, 0.02, 1.6));
}
