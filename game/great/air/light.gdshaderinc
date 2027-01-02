// The light and the air of the great wood: a real sun with real shadows, over it a roof of leaves that is nothing but a picture of its gaps, looked through
// along the sun's way, and over that the clouds. So spots of sun lie on the ground, climb over a log and a fern, and wander with the hours, the wind and the clouds.
// air.gd hands the numbers over. `spot`, `high_map` and `mist_map` are the overview of the whole land that is loaded.
#ifndef GREAT_LIGHT
#define GREAT_LIGHT
#include "res://great/planet.gdshaderinc"
#define ROOF 15.0
#define SKY_TILE 9000.0                                        // metres the sky's picture is wide
global uniform vec3 wood_sun_to;                               // towards the sun, at night the moon
global uniform vec3 wood_sun;                                  // its light
global uniform vec3 wood_up;                                   // what the sky gives a face that looks up, under an open roof
global uniform vec3 wood_down;                                 // and what comes back from the ground
global uniform vec3 wood_air;                                  // what far things turn into
global uniform vec3 wood_glow;                                 // the air towards the sun
global uniform vec3 wood_white;                                // the mist
global uniform vec4 wood_rim;                                  // the sky's rim, where the farthest land ends; how much haze a metre of free air has
global uniform vec4 wood_west;                                 // the same under the sun; how much more of it lies down in the valleys
global uniform vec4 wood_haze;                                 // after how many metres two thirds are haze, how blind the eye is for colour, how far the eye is out of the wood, how open the roof is
global uniform vec4 wood_mist;                                 // how thick the mist is (a metre of it), how high it stands over a hollow's floor, where its top lies at the eye, how soft the top is
global uniform vec4 wood_cloud;                                // how far the clouds have gone (x, z), how much of the sky they cover, how dark their shade is
global uniform vec4 wood_wet;                                  // how wet everything is, rain that falls, wind, the time for the wind
global uniform vec4 wood_drops;                                // what comes through the crowns while it rains, drops long after it, steam, how high the clouds are
global uniform vec4 wood_gust;                                 // which way the wind goes (x, z), how far its gusts have come, how strong they are
global uniform vec4 wood_year;                                 // how far the leaves have turned, how many have fallen, nothing, snow (not yet)
global uniform sampler2D wood_sky : filter_linear_mipmap, repeat_enable;     // great/air/sky.png: heaps, small bulges, veils, where much is gathered
uniform sampler2D gaps : filter_linear_mipmap, repeat_enable, hint_default_black;       // holes in the roof: r sharp, g blurred (12 m)
global uniform vec4 wood_mist_area;                            // where mist_map begins, how wide it is
global uniform vec4 wood_foot_0;                               // where somebody treads: place and how wide
global uniform vec4 wood_foot_1;
global uniform vec4 wood_foot_2;
global uniform vec4 wood_foot_3;
// The overview: one layer for each tile of 32 m, 16 x 16 of them, used again and again while one rides on, so that a tile that comes changes its own layer only.
uniform sampler2DArray spot : filter_linear, repeat_disable, hint_default_white;         // r sky, g how free the ground is, b trodden or bare, a rush; 1/2 m
uniform sampler2DArray high_map : filter_linear, repeat_disable; // the ground: r its height, g how high it lies over the water; 1/4 m
uniform sampler2D mist_map : filter_linear, repeat_disable, hint_default_black;         // r: how high the floor of the hollow lies that this place belongs to

/// where a place lies in every picture of the overview. Each layer has half a metre of its neighbours round it
vec3 in_spot(vec2 xz) {
	vec2 q = xz / 32.0, t = floor(q);
	ivec2 i = ivec2(t) & ivec2(15);
	return vec3(((q - t) * 32.0 + 0.5) / 33.0, float(i.y * 16 + i.x));
}

/// what the overview says of a place, see `spot`
vec4 spot_at(vec2 xz) {
	return textureLod(spot, in_spot(xz), 0.0);
}

vec2 bed_at(vec2 xz) {
	return textureLod(high_map, in_spot(xz), 0.0).rg;
}

/// how far away on the ground, counted from the eye that looks, also while shade is drawn
float away_from(vec3 at, mat4 eye) {
	return length(at.xz - eye[3].xz);
}

/// how much cloud there is over this place of the clouds' own height, 0 to 1 and a little more where it is thick. The same sum stands in air.gd (cloud_at)
float heap_at(vec2 q, float cover) {
	vec4 s = textureLod(wood_sky, (q + wood_cloud.xy) / SKY_TILE, 0.0);
	float broad = textureLod(wood_sky, (q + wood_cloud.xy) / (SKY_TILE * 4.0) + 0.31, 0.0).a;
	return s.r * 0.80 + broad * 0.20 - (0.5 + (0.5 - cover) * 0.90);
}

/// what a cloud leaves of the sun here
float clouded(vec3 at) {
	if (wood_cloud.w < 0.01) {
		return 1.0;
	}
	vec2 q = at.xz + wood_sun_to.xz / max(wood_sun_to.y, 0.08) * wood_drops.w;
	return 1.0 - wood_cloud.w * smoothstep(-0.02, 0.10, heap_at(q, wood_cloud.z));
}

/// how much sun comes through the roof to this place, 0 to 1. The gaps lie in a plane that looks at the sun: each of them draws one beam, and its spot is round on
/// a trunk in the evening and long on the ground, as it should be
float sun_through(vec3 at) {
	vec3 side = normalize(vec3(wood_sun_to.z, 0.0, -wood_sun_to.x) + vec3(1e-4, 0.0, 0.0));
	vec3 rise = cross(wood_sun_to, side);
	vec2 q = vec2(dot(at, side), dot(at, rise));
	float t = wood_wet.w;
	q += vec2(sin(t * 0.83 + q.y * 0.35), cos(t * 0.67 + q.x * 0.31)) * 0.05 * (0.4 + wood_wet.z);
	vec2 brook = at.xz + wood_sun_to.xz / max(wood_sun_to.y, 0.35) * 7.0;      // the roof is open over the brook
	float open = spot_at(brook).r;
	float a = textureLod(gaps, q / 12.0, 0.0).r;
	float b = textureLod(gaps, q.yx / 17.0 + 0.37, 0.0).r;
	float more = (wood_haze.w - 0.5) * 0.5 + 0.22 * smoothstep(0.45, 0.95, open) - 0.14 * smoothstep(0.34, 0.20, open)      // and nearly closed where the trees stand close
			- 0.10 * smoothstep(0.55, 0.05, wood_sun_to.y);      // low light has a longer way through the crowns
	float torn = textureLod(gaps, q / 2.3, 0.0).g - 0.5;            // leaves that stand in the gap
	float l = smoothstep(0.30, 1.02, a + more + torn * 0.55) + 0.75 * smoothstep(0.34, 1.05, b + more + torn * 0.5);
	l = min(l, 1.0);
	if (open > 0.84) {                                          // a meadow: no roof here, and none on the sun's way down to it. Real trees still throw their own shade
		vec2 way = wood_sun_to.xz / max(wood_sun_to.y, 0.25);
		float free = min(min(open, spot_at(at.xz).r), min(spot_at(at.xz + way * 12.0).r, spot_at(at.xz + way * 20.0).r));
		l = mix(l, 1.0, smoothstep(0.84, 0.96, free));
	}
	return l;
}

/// near the eye the crowns throw their own shade. The roof's picture is then only the small leaves between them, and takes over where that shade ends
float under_crowns(vec3 at, vec3 eye) {
	float far = smoothstep(30.0, 42.0, length(at - eye));
	return (mix(0.25, 0.0, far) + mix(0.75, 1.0, far) * sun_through(at)) * clouded(at);
}

/// a real crown has more small holes than its plain shape that throws the shade
float leaked(float lit, float gate) {
	return mix(max(gate - 0.25, 0.0) * 0.75, gate, lit);
}

/// trunks. In low sun the flat boughs of a hundred crowns lie between them and the sun, more than the near ones that throw real shade: without the picture that shade is level stripes
float under_crowns_up(vec3 at, vec3 eye) {
	float low = smoothstep(0.50, 0.12, wood_sun_to.y);
	float through = sun_through(at);
	return mix(mix(0.9, 0.06 + 0.94 * through, low), through * 0.8, smoothstep(30.0, 42.0, length(at - eye))) * clouded(at);
}

float sky_at(vec3 at) {
	float s = spot_at(at.xz).r;
	return mix(s, 1.0, smoothstep(6.0, 22.0, at.y - bed_at(at.xz).r));
}

/// the sky's light through green leaves, and after sunset the warm side of it, on what looks to the west
vec3 from_sky(vec3 face, float open) {
	vec3 leafy = mix(vec3(0.90, 1.0, 0.78), vec3(1.08, 0.98, 0.64), wood_year.x);
	float west = smoothstep(0.12, -0.02, wood_sun_to.y) * (dot(face.xz, normalize(wood_sun_to.xz + vec2(1e-4))) * 0.5 + 0.35);
	return (mix(wood_down, wood_up, face.y * 0.5 + 0.5) + wood_glow * 1.3 * max(west, 0.0)) * mix(leafy * 0.50, vec3(1.0), open);
}

/// in the dark the eye sees shapes and hardly any colour, and red goes first
vec3 by_dark(vec3 c) {
	return mix(c, dot(c, vec3(0.22, 0.62, 0.16)) * vec3(0.94, 1.0, 1.06), wood_haze.y * 0.9);
}

/// an unshaded material in Compatibility writes straight into the picture: its light has to be turned into picture values first
vec3 shown(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, pow(c, vec3(1.0 / 2.4)) * 1.055 - 0.055, step(vec3(0.0031), c));
}

float noise_dot(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

/// where the mist ends over this place
float mist_top(vec2 xz) {
	return textureLod(mist_map, (xz - wood_mist_area.xy) / wood_mist_area.z, 0.0).r + wood_mist.y;
}

/// the mist between eye and place, in metres of full mist. It lies flat as a lake in each hollow, so the two ends are enough to know all of the way
float mist_between(float eye_over, float at_over, float d, float s) {
	vec2 h = vec2(eye_over, at_over) / s;
	vec2 f = min(h, vec2(0.0)) - log(1.0 + exp(-min(abs(h), vec2(30.0))));
	float w = h.y - h.x;
	return d * clamp(abs(w) > 0.02 ? (f.y - f.x) / w : 1.0 / (1.0 + exp(clamp(h.x, -30.0, 30.0))), 0.0, 1.0);
}

/// The air over the crowns, for miles, seen from a hill. Blue light goes first, so a near ridge turns bluish, and the farthest is as pale as the sky behind it. Haze lies
/// thicker down in the valleys, so every ridge stands out from the one behind it; and on a morning with mist they are lakes of white
vec4 far_to(vec3 at, vec3 eye) {
	vec3 to = at - eye;
	float d = length(to);
	vec2 flat_ = normalize(to.xz + vec2(1e-4));
	float side = dot(flat_, normalize(wood_sun_to.xz + vec2(1e-5))) * 0.5 + 0.5;
	vec3 rim = mix(wood_rim.rgb, wood_west.rgb, side * side * side);
	vec2 h = exp(-max(vec2(eye.y, at.y), vec2(0.0)) / 70.0);      // 70 m up there is a third of what lies at the sea
	float w = at.y - eye.y;
	float low = abs(w) > 1.0 ? abs(70.0 * (h.x - h.y) / w) : h.x;
	vec3 left = exp(-d * (wood_rim.a + wood_west.a * low) * mix(vec3(1.0), vec3(0.84, 1.0, 1.26), 0.35 + 0.65 * min(wood_sun.g * 0.4, 1.0)));      // under a grey sky it is grey
	float all = 1.0 - left.g;
	vec3 c = rim * (1.0 - left) / max(all, 0.0001);
	if (wood_mist.x > 0.0002) {
		// from above only what stands over the crowns is seen of it, a thin white that fills the low ground between two ridges
		float free = exp(-wood_mist.x * 0.55 * mist_between(eye.y - wood_mist.z - 11.0, at.y - mist_top(at.xz) - 11.0, d, 9.0));
		float more = 1.0 - (1.0 - all) * free;
		c = (c * all * free + (wood_white * 1.25 + wood_glow * 0.9 * pow(side, 6.0)) * (1.0 - free)) / max(more, 0.0001);
		all = more;
	}
	return vec4(c, all);
}

/// the air between the eye and a place: its colour, and how much of it
vec4 air_to(vec3 at, vec3 eye) {
	if (wood_haze.z > 0.999) {
		return far_to(at, eye);
	}
	vec3 to = at - eye;
	float d = length(to);
	float s = max(dot(to / max(d, 0.001), wood_sun_to), 0.0);
	float clear = exp(-pow(d / wood_haze.x, 1.1));
	float s8 = pow(s, 8.0);
	vec3 c = wood_air + wood_glow * (s * s * s + 1.7 * s8 * s8 + 3.6 * pow(s8, 10.0) * clouded(eye));      // where a low sun stands behind the trees the air blazes, round and soft
	if (wood_mist.x < 0.0002) {
		vec4 near = vec4(c, 1.0 - clear);
		return wood_haze.z > 0.001 ? mix(near, far_to(at, eye), wood_haze.z) : near;
	}
	float free = exp(-wood_mist.x * mist_between(eye.y - wood_mist.z, at.y - mist_top(at.xz), d, wood_mist.w));
	float all = 1.0 - clear * free;
	vec4 near = vec4((c * (1.0 - clear) * free + (wood_white + wood_glow * 0.9 * s * s * s * s) * (1.0 - free)) / max(all, 0.0001), all);
	return wood_haze.z > 0.001 ? mix(near, far_to(at, eye), wood_haze.z) : near;
}

/// rain makes things darker and a little shiny, moss only greener
vec3 wetted(vec3 col, float drinks) {
	return col * mix(vec3(1.0), vec3(0.58, 0.56, 0.55), wood_wet.x * drinks);
}

/// how strongly the wind blows here just now, 0 to 1. Gusts are wide bands that come over the wood: one sees and hears them come through the crowns
float gust_at(vec2 xz) {
	vec2 q = vec2(dot(xz, wood_gust.xy) - wood_gust.z, dot(xz, vec2(-wood_gust.y, wood_gust.x)));
	float n = textureLod(wood_sky, vec2(q.x / 420.0, q.y / 900.0), 2.0).r;
	return wood_gust.w * (0.25 + 0.75 * smoothstep(0.35, 0.95, n));
}

/// a leaf's green through the autumn: gold first, copper later. Every tree has its own day, every leaf nearly. tree, leaf: 0 to 1
vec3 autumn(vec3 green, float tree, float leaf) {
	if (wood_year.x < 0.005) {
		return green;
	}
	float t = smoothstep(0.0, 1.0, wood_year.x * 2.1 - 0.85 * tree - 0.25 * leaf);
	float old = smoothstep(0.55, 1.15, wood_year.x * 1.25 - 0.45 * tree + 0.25 * leaf);
	return mix(green, mix(vec3(0.500, 0.405, 0.070), vec3(0.430, 0.252, 0.072), old) * (0.10 + 2.4 * dot(green, vec3(0.3, 0.6, 0.1))), t);
}

/// is this leaf down already?
bool fallen(float tree, float leaf) {
	return fract(leaf * 7.77 + 0.13) < wood_year.y * 1.35 - 0.35 * tree;
}

/// does a thing leave out this dot, because it isn't there yet, or not any more? One goes where the other comes
bool gone(vec2 at_dot, float d, vec2 starts, vec2 ends) {
	float n = noise_dot(at_dot);
	return n < smoothstep(ends.x, ends.y, d) || n >= smoothstep(starts.x, starts.y, d);
}
#endif
