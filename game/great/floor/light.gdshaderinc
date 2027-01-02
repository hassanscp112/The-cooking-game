// The light in the first forest: a real sun with real shadows, and over it a roof of leaves that is nothing but a picture of its gaps,
// looked through along the sun's way. So spots of sun lie on the ground, climb over a log and a fern, and wander with the hours and the wind.
// floor.gd hands the numbers over, hour by hour. `spot` and `high_map` are the overview of the whole land that is loaded.
#include "res://great/planet.gdshaderinc"
#define ROOF 15.0
global uniform vec3 wood_sun_to;                               // towards the sun
global uniform vec3 wood_sun;                                  // its light
global uniform vec3 wood_up;                                   // what the sky gives a face that looks up, under an open roof
global uniform vec3 wood_down;                                 // and what comes back from the ground
global uniform vec3 wood_air;                                  // what far things turn into
global uniform vec3 wood_glow;                                 // the air towards the sun
global uniform vec4 wood_haze;                                 // after how many metres most is haze, mist near the ground, how high that is, how open the roof
global uniform vec4 wood_wet;                                  // how wet everything is, rain that falls, wind, the hour's own time for the wind
uniform sampler2D gaps : filter_linear_mipmap, repeat_enable, hint_default_black;       // holes in the roof: r sharp, g blurred (12 m)
global uniform vec4 wood_foot_0;                               // where somebody treads: place and how wide
global uniform vec4 wood_foot_1;
global uniform vec4 wood_foot_2;
global uniform vec4 wood_foot_3;
// The overview: one layer for each tile of 32 m, 16 x 16 of them, used again and again while one rides on, so that a tile that comes changes its own layer only.
uniform sampler2DArray spot : filter_linear, repeat_disable, hint_default_white;         // r sky, g how free the ground is, b trodden or bare, a rush; 1/2 m
uniform sampler2DArray high_map : filter_linear, repeat_disable; // the ground: r its height, g how high it lies over the water; 1/4 m

/// where a place lies in every picture of the overview. Each layer has half a metre of its neighbours round it
vec3 in_spot(vec2 xz) {
	vec2 q = xz / 32.0, t = floor(q);
	ivec2 i = ivec2(t) & ivec2(15);
	return vec3(((q - t) * 32.0 + 0.5) / 33.0, float(i.y * 16 + i.x));
}

vec2 bed_at(vec2 xz) {
	return textureLod(high_map, in_spot(xz), 0.0).rg;
}

/// how far away on the ground, counted from the eye that looks, also while shade is drawn
float away_from(vec3 at, mat4 eye) {
	return length(at.xz - eye[3].xz);
}

/// how much sun comes through the roof to this place, 0 to 1
float sun_through(vec3 at) {
	vec2 q = at.xz + wood_sun_to.xz / max(wood_sun_to.y, 0.16) * (ROOF - min(at.y - bed_at(at.xz).r, 12.0));
	float t = wood_wet.w;
	vec2 sway = vec2(sin(t * 0.83 + q.y * 0.35), cos(t * 0.67 + q.x * 0.31)) * 0.05 * (0.4 + wood_wet.z);
	vec2 brook = (at.xz + wood_sun_to.xz / max(wood_sun_to.y, 0.16) * 7.0);      // the roof is open over the brook
	float open = textureLod(spot, in_spot(brook), 0.0).r;
	float a = textureLod(gaps, (q + sway) / 12.0, 0.0).r;
	float b = textureLod(gaps, (q.yx - sway * 1.7) / 17.0 + 0.37, 0.0).r;
	float more = (wood_haze.w - 0.5) * 0.5 + 0.22 * smoothstep(0.45, 0.95, open) - 0.14 * smoothstep(0.34, 0.20, open);      // and nearly closed where the trees stand close
	float torn = textureLod(gaps, (q + sway * 2.0) / 2.3, 0.0).g - 0.5;             // leaves that stand in the gap
	float l = smoothstep(0.30, 1.02, a + more + torn * 0.55) + 0.75 * smoothstep(0.34, 1.05, b + more + torn * 0.5);
	return min(l, 1.0);
}

/// near the eye the crowns throw their own shade. The roof's picture is then only the small leaves between them, and takes over where that shade ends
float under_crowns(vec3 at, vec3 eye) {
	return mix(0.25, 0.0, smoothstep(30.0, 42.0, length(at - eye))) + mix(0.75, 1.0, smoothstep(30.0, 42.0, length(at - eye))) * sun_through(at);
}

/// a real crown has more small holes than its plain shape that throws the shade
float leaked(float lit, float gate) {
	return mix(max(gate - 0.25, 0.0) * 0.75, gate, lit);
}

/// trunks: none of that picture from near, in low sun it lies as stripes on them
float under_crowns_up(vec3 at, vec3 eye) {
	return mix(0.9, sun_through(at) * 0.6, smoothstep(30.0, 42.0, length(at - eye)));
}

float sky_at(vec3 at) {
	float s = textureLod(spot, in_spot(at.xz), 0.0).r;
	return mix(s, 1.0, smoothstep(6.0, 22.0, at.y - bed_at(at.xz).r));
}

/// the sky's light through green leaves
vec3 from_sky(vec3 face, float open) {
	vec3 leafy = vec3(0.90, 1.0, 0.78);
	return mix(wood_down, wood_up, face.y * 0.5 + 0.5) * mix(leafy * 0.50, vec3(1.0), open);
}

/// an unshaded material in Compatibility writes straight into the picture: its light has to be turned into picture values first
vec3 shown(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, pow(c, vec3(1.0 / 2.4)) * 1.055 - 0.055, step(vec3(0.0031), c));
}

float noise_dot(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

vec4 air_to(vec3 at, vec3 eye) {
	vec3 to = at - eye;
	float d = length(to);
	vec3 way = to / max(d, 0.001);
	vec3 c = wood_air + wood_glow * pow(max(dot(way, wood_sun_to), 0.0), 3.0);
	float f = 1.0 - exp(-pow(d / wood_haze.x, 1.35));
	float top = wood_haze.z;
	float low = wood_haze.y * (1.0 - exp(-d * 0.055)) * (1.0 - smoothstep(top * 0.3, top, (at.y - bed_at(at.xz).r) * 0.6 + (eye.y - bed_at(eye.xz).r) * 0.4));
	return vec4(c, 1.0 - (1.0 - f) * (1.0 - low));
}

/// rain makes things darker and a little shiny, moss only greener
vec3 wetted(vec3 col, float drinks) {
	return col * mix(vec3(1.0), vec3(0.58, 0.56, 0.55), wood_wet.x * drinks);
}

/// does a thing leave out this dot, because it isn't there yet, or not any more? One goes where the other comes
bool gone(vec2 at_dot, float d, vec2 starts, vec2 ends) {
	float n = noise_dot(at_dot);
	return n < smoothstep(ends.x, ends.y, d) || n >= smoothstep(starts.x, starts.y, d);
}
