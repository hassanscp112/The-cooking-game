// What everything of the grey ride shares: where the land is, how high, the light of the hour, the haze, and that the world is round.
// Places "on the land" are metres from its north-west corner: x to the east, y (z) to the south. The engine's zero lies at g_zero and comes along with whoever rides.
global uniform vec2 g_zero;
global uniform vec3 g_eye;
global uniform float world_bent;
global uniform sampler2D world_noise : filter_nearest, repeat_enable;
global uniform vec3 g_sun;
global uniform vec3 g_sun_col;
global uniform vec3 g_amb;
global uniform vec3 g_near_sky;
global uniform vec3 g_top_sky;
global uniform vec3 g_by_sun;
global uniform float g_haze;
global uniform float g_trees;
global uniform sampler2D g_puffs : filter_linear_mipmap, repeat_enable;
#ifdef LAND
global uniform sampler2D t_near : filter_nearest, repeat_disable;
global uniform sampler2D t_wet : filter_nearest, repeat_disable;
global uniform sampler2D t_steep : filter_linear_mipmap, repeat_disable;
global uniform sampler2D t_roof : filter_linear_mipmap, repeat_disable;
global uniform sampler2D t_far : filter_linear, repeat_disable;
global uniform sampler2D t_world : filter_linear, repeat_disable;
global uniform vec4 g_world;                      // where the map of the world begins, its cell, how many columns
#endif

const float WIDE = 6656.0;
const float RING_IN = 88.0;                     // here real trees begin to give way to their pictures,
const float RING_OUT = 112.0;                    // and here the last one has

float drop(vec2 to) { return dot(to, to) * world_bent; }

bool dotted(vec2 at, float much, bool other) {
	bool in_ = (texelFetch(world_noise, ivec2(at) & ivec2(63), 0).r * 255.0 + 0.5) / 256.0 < much;
	return in_ == other;
}

vec3 sky_way(vec3 way) {
	float up = max(way.y, 0.0);
	float s = max(dot(way, g_sun), 0.0);
	vec3 c = mix(g_near_sky, g_top_sky, 1.0 - exp(-up * 3.6));
	return c + (g_by_sun - c) * (0.40 * pow(s, 5.0) * exp(-up * 2.6) + 0.25 * pow(s, 40.0));
}

/// how much of the far haze lies before something, and its colour
vec4 haze(vec3 at) {
	vec3 to = at - g_eye;
	float d = length(to);
	vec3 way = normalize(vec3(to.x, 0.02 * d, to.z));
	return vec4(sky_way(way), 1.0 - exp(-d * g_haze));
}

vec3 from_sky(vec3 n) { return g_amb * (0.68 + 0.32 * n.y); }

#ifdef LAND
float two(vec2 v) { return (v.x * 255.0 + v.y * 65280.0) / 65535.0; }

float near_h(vec2 p) {
	p = clamp(p, vec2(0.0), vec2(WIDE - 0.01));
	ivec2 i = ivec2(floor(p));
	vec2 f = p - vec2(i);
	float a = two(texelFetch(t_near, i, 0).ra), b = two(texelFetch(t_near, i + ivec2(1, 0), 0).ra);
	float c = two(texelFetch(t_near, i + ivec2(0, 1), 0).ra), d = two(texelFetch(t_near, i + ivec2(1, 1), 0).ra);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y) * 360.0 - 40.0;
}

float four(sampler2D t, vec2 u) {
	vec2 most = vec2(textureSize(t, 0)) - 1.001;
	u = clamp(u, vec2(0.0), most);
	ivec2 i = ivec2(floor(u));
	vec2 f = u - vec2(i);
	float a = two(texelFetch(t, i, 0).rg), b = two(texelFetch(t, i + ivec2(1, 0), 0).rg);
	float c = two(texelFetch(t, i + ivec2(0, 1), 0).rg), d = two(texelFetch(t, i + ivec2(1, 1), 0).rg);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y) * 1100.0 - 60.0;
}

float within(vec2 p, float lo, float hi) { return min(min(p.x - lo, hi - p.x), min(p.y - lo, hi - p.y)); }

/// 1 on the land itself, 0 beyond
float on_land(vec2 p) { return smoothstep(0.0, 16.0, within(p, 0.0, WIDE)); }

float by_far(vec2 p) { return smoothstep(0.0, 600.0, within(p, -1472.0, 8128.0)); }

float height_of(vec2 p) {
	float k = on_land(p);
	if (k >= 1.0) return near_h(p);
	float f = by_far(p);
	float h = f > 0.0 ? four(t_far, (p + 1472.0) / 4.0) : 0.0;
	if (f < 1.0) h = mix(four(t_world, (p - g_world.xy) / g_world.z - 0.5), h, f);
	return k > 0.0 ? mix(h, near_h(p), k) : h;
}

/// water and wood beyond the land
vec2 cover_far(vec2 p) {
	float f = by_far(p);
	vec2 a = f > 0.0 ? textureLod(t_far, ((p + 1472.0) / 4.0 + 0.5) / 2401.0, 0.0).ba : vec2(0.0);
	return f < 1.0 ? mix(textureLod(t_world, (p - g_world.xy) / g_world.z / g_world.w, 0.0).ba, a, f) : a;
}

/// level of the water here, -100: none
float level_of(vec2 p) {
	ivec2 i = ivec2(round(p / 2.0));
	if (i.x < 0 || i.y < 0 || i.x > 3327 || i.y > 3327) return -100.0;
	vec2 v = texelFetch(t_wet, i, 0).ra;
	return v.x + v.y == 0.0 ? -100.0 : two(v) * 360.0 - 40.0;
}

/// r: how high the crowns stand, g: how much of the ground they cover, b: water, a: road
vec4 roof_of(vec2 p, float lod) {
	float k = on_land(p);
	vec4 a = k > 0.0 ? textureLod(t_roof, p / WIDE, lod) * vec4(42.5, 1.0, 1.0, 1.0) : vec4(0.0);
	if (k >= 1.0) return a;
	vec2 c = cover_far(p);
	return mix(vec4(28.0, c.y, c.x, 0.0), a, k);
}

/// so far the ground has risen into the crowns. Under them nobody sees it, and it fills what the thinned out trees leave open
float risen(float d) { return g_trees * smoothstep(260.0, 950.0, d); }

vec3 waves(vec2 p, float d) {
	float t = TIME * 0.35;
	vec2 a = textureLod(g_puffs, p / 13.0 + vec2(t * 0.11, t * 0.05), 1.0).rg - 0.5;
	vec2 b = textureLod(g_puffs, p / 5.3 - vec2(t * 0.09, t * 0.13), 1.0).gr - 0.5;
	return normalize(vec3((a.x + b.x) * 0.20, 1.0 + d * 0.004, (a.y + b.y) * 0.20));
}

/// water as one sees it from here: the sky in it, and under steep looks its own dark
vec3 water_col(vec2 p, vec3 at, float shade) {
	vec3 to = at - g_eye;
	float d = length(to);
	vec3 n = waves(p, d);
	vec3 way = to / d;
	float f = 0.03 + 0.97 * pow(1.0 - clamp(-dot(way, n), 0.0, 1.0), 5.0);
	vec3 r = reflect(way, n);
	r.y = abs(r.y);
	vec3 c = mix(vec3(0.115, 0.125, 0.135) * (g_amb + g_sun_col * 0.6) * 1.5, sky_way(normalize(r)) * shade, f);
	return c + g_by_sun * pow(max(dot(normalize(r), g_sun), 0.0), 260.0) * 0.7 * shade;
}
#endif
