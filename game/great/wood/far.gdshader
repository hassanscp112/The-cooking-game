// The land from about 190 m on, out to the horizon: rings of squares round the eye, each twice as coarse as the one inside. Towards its edge a ring turns into the
// next one, so nothing jumps. From 260 m on the ground rises into the crowns: under them nobody sees it, and it fills what the ever fewer trees leave open.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
#include "res://great/floor/light.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // the floor's piles, only their middle colours
uniform sampler2D land_h : filter_linear, repeat_disable;      // ground or water, every 4 m
uniform sampler2D land_c : filter_linear_mipmap, repeat_disable;      // r how high the crowns stand (/ 42.5 m), g how closed they are, b over a half water, under it road, a dark kinds of trees
uniform sampler2D near_h : filter_nearest, repeat_disable;      // beyond the land, every 16 m: two bytes, a quarter of a metre
uniform sampler2D near_c : filter_linear, repeat_disable;       // r water, g wood
uniform sampler2D world_h : filter_nearest, repeat_disable;     // and beyond that, every 73 m
uniform sampler2D world_c : filter_linear, repeat_disable;
uniform vec4 land;                                            // where it begins, how wide it is
uniform vec4 near_;                                           // where it begins, metres a cell, how many
uniform vec4 world_;
uniform float wide = 4.0;                                     // metres a square
uniform vec3 hole = vec3(0.0);                                // the finer ring inside: its middle, and how far it reaches
uniform vec2 starts = vec2(182.0, 190.0);
uniform vec3 sky_top = vec3(0.3, 0.45, 0.7);                       // the sky overhead and at its rim, for the water
uniform vec3 sky_rim = vec3(0.7, 0.8, 0.85);
varying highp vec3 at;
varying float lit_;

vec3 mean(int i) {
	return textureLod(tiles, vec3(0.5, 0.5, float(i)), 20.0).rgb;
}

float number(sampler2D t, ivec2 i) {
	vec2 v = round(texelFetch(t, i, 0).rg * 255.0);
	float n = v.x + v.y * 256.0;
	return (n > 32767.0 ? n - 65536.0 : n) * 0.25;
}

float between(sampler2D t, vec2 u) {
	u = clamp(u, vec2(0.0), vec2(textureSize(t, 0)) - 1.001);
	ivec2 i = ivec2(floor(u));
	vec2 f = u - vec2(i);
	return mix(mix(number(t, i), number(t, i + ivec2(1, 0)), f.x), mix(number(t, i + ivec2(0, 1)), number(t, i + ivec2(1, 1)), f.x), f.y);
}

float within(vec2 p, vec2 from, float w) {
	vec2 q = min(p - from, from + w - p);
	return min(q.x, q.y);
}

float on_land(vec2 p) { return smoothstep(0.0, 24.0, within(p, land.xy, land.z)); }
float on_near(vec2 p) { return smoothstep(0.0, 600.0, within(p, near_.xy, near_.z * near_.w)); }

float height_of(vec2 p) {
	float k = on_land(p);
	float h = k > 0.0 ? textureLod(land_h, (p - land.xy) / land.z, 0.0).r : 0.0;
	if (k >= 1.0) {
		return h;
	}
	float f = on_near(p);
	float o = f > 0.0 ? between(near_h, (p - near_.xy) / near_.z - 0.5) : 0.0;
	if (f < 1.0) {
		o = mix(between(world_h, (p - world_.xy) / world_.z - 0.5), o, f);
	}
	return mix(o, h, k);
}

/// as land_c: how high the crowns stand in metres, how closed they are, water (over 0.5) or road, dark kinds
vec4 cover_of(vec2 p, float lod) {
	float k = on_land(p);
	vec4 c = k > 0.0 ? textureLod(land_c, (p - land.xy) / land.z, lod) : vec4(0.0);
	c.r *= 42.5;
	if (k >= 1.0) {
		return c;
	}
	float f = on_near(p);
	vec2 o = f > 0.0 ? textureLod(near_c, (p - near_.xy) / (near_.z * near_.w), 0.0).rg : vec2(0.0);
	if (f < 1.0) {
		o = mix(textureLod(world_c, (p - world_.xy) / (world_.z * world_.w), 0.0).rg, o, f);
	}
	return mix(vec4(27.0, o.g * 0.86, 0.5 + 0.5 * o.r, 0.25), c, k);
}

float risen(float d) { return smoothstep(260.0, 950.0, d); }

void vertex() {
	vec2 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xz;
	vec2 p = round((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / wide) * wide;
	vec2 e = abs(p - eye) / (wide * 96.0);
	float turns = clamp((max(e.x, e.y) - 0.70) / 0.21, 0.0, 1.0);
	p -= mod(p, 2.0 * wide) * turns;
	float d = distance(p, eye);
	float h = height_of(p);
	float up = risen(d);
	if (up > 0.0) {
		vec4 c = cover_of(p, clamp(log2(wide / 4.0), 0.0, 5.0));
		h += up * c.r * 0.80 * smoothstep(0.25, 0.75, c.g);
	}
	at = vec3(p.x, h, p.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at.x, h - drop(p - eye), at.z, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = at.xz;
	if (hole.z > 0.0 && max(abs(p.x - hole.x), abs(p.y - hole.y)) < hole.z) {
		discard;
	}
	float away = length(p - CAMERA_POSITION_WORLD.xz);
	if (away < starts.y && noise_dot(FRAGCOORD.xy) >= smoothstep(starts.x, starts.y, away)) {
		discard;
	}
	float d = length(at - CAMERA_POSITION_WORLD);
	float g = max(4.0, d * 0.005);
	vec2 s = vec2(height_of(p + vec2(g, 0.0)) - height_of(p - vec2(g, 0.0)), height_of(p + vec2(0.0, g)) - height_of(p - vec2(0.0, g))) / (2.0 * g);
	vec4 c = cover_of(p, max(0.0, log2(d / 900.0)));
	// what stands over the ground is a wood seen from the side, also where its square reaches out over the water or a meadow
	float stands = risen(away) * smoothstep(2.0, 5.0 + 0.08 * wide, at.y - height_of(p));
	float up = max(risen(away) * smoothstep(0.25, 0.75, c.g), stands);
	float sky = 1.0 - c.g;
	float road = smoothstep(0.08, 0.45, 0.5 - c.b) * (1.0 - up);
	float water = smoothstep(0.66, 0.76, c.b) * (1.0 - stands);
	// the floor: leaves under the crowns, green in the open, the road's earth. Mean colours only, as the nearer ground from 60 m on (ground_body)
	float tone = textureLod(gaps, p * 0.021, 2.0).g;
	float tuft = textureLod(gaps, p * 0.11, max(log2(d * 0.03), 0.0)).g;
	vec3 col = mix(mean(1), mean(0), 0.45) * 0.78 * (0.80 + 0.45 * tone);
	float turf = smoothstep(0.60, 0.86, sky + 0.20 * (tone - 0.5)) * (1.0 - smoothstep(0.8, 1.3, length(s)));      // a meadow, as the nearer ground paints it from 34 m on
	float gold = gold_at(p);
	vec3 blades = mix(vec3(0.150, 0.195, 0.048), vec3(0.285, 0.262, 0.112), clamp(0.18 + 0.72 * gold + 0.25 * (tuft - 0.5), 0.0, 1.0));
	col = mix(col, blades * (0.58 + 0.72 * tuft), turf);
	col = mix(col, mean(6) * 0.9, road * 0.8);
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	float sees = 0.35 + 0.65 * sky;
	float leafy = 0.0;
	lit_ = mix(1.0, 0.16, smoothstep(0.1, 0.8, c.g));
	if (up > 0.0) {                                            // and the roof of crowns, in the same colours as the trees' pictures (tree_picture), each crown a dome of its own
		float l = max(log2(d / 700.0), 0.0);
		vec2 q = p + at.y * vec2(1.9, -1.3);                     // or a wall has nothing but upright stripes
		vec2 w = vec2(textureLod(gaps, q / 75.0, 2.0 + l).g - textureLod(gaps, q / 75.0 + vec2(0.05, 0.0), 2.0 + l).g, textureLod(gaps, q / 75.0, 2.0 + l).g - textureLod(gaps, q / 75.0 + vec2(0.0, 0.05), 2.0 + l).g);
		vec3 crown = mix(vec3(0.046, 0.069, 0.0105), vec3(0.024, 0.041, 0.010), c.a) * 2.0 * (0.72 + 0.56 * textureLod(gaps, q / 210.0 + 0.3, 1.0 + l).g);
		float front = 1.0 - abs(normalize(cross(dFdx(at), dFdy(at))).y);      // the wood's edge seen from outside: trunks and shade
		crown *= vec3(1.10, 1.0, 1.02) * mix(1.0, 0.45, smoothstep(0.15, 0.7, front));
		float tree = fract(dot(floor(q / 9.0), vec2(0.37, 0.71)));
		crown = autumn(mix(vec3(dot(crown, vec3(0.3, 0.59, 0.11))), crown, 0.72), tree, 0.5);
		col = mix(col, crown, up);
		n = normalize(mix(n, normalize(n + vec3(w.x, 0.0, w.y) * 5.0), up));
		sees = mix(sees, 0.72, up);
		leafy = up;
		lit_ = mix(lit_, 0.62, up);
	}
	float sun_ = clouded(at);
	col = by_dark(col);
	lit_ *= sun_;
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.35 * up));
	vec3 glow = col * from_sky(n, sees) + leafy * col * vec3(0.84, 0.86, 0.56) * (wood_up * 0.45 + wood_sun * 0.10 * sun_) * 0.6;
	if (water > 0.01) {                                       // the sky in it, and close to its banks the trees behind them
		vec3 to = (at - CAMERA_POSITION_WORLD) / d;
		vec2 f2 = vec2(textureLod(gaps, p / 23.0 + TIME * 0.004, 2.0).g, textureLod(gaps, p / 17.0 - TIME * 0.005, 2.0).g) - 0.5;
		vec3 face = normalize(vec3(f2.x * 0.10, 1.0, f2.y * 0.10));
		float f = 0.03 + 0.97 * pow(1.0 - clamp(-dot(to, face), 0.0, 1.0), 5.0);
		vec3 r = reflect(to, face);
		r.y = abs(r.y);
		float wide_ = smoothstep(0.62, 0.95, cover_of(p + r.xz * 60.0, 3.0).b);
		vec3 trees_ = mix(vec3(0.046, 0.062, 0.020) * (wood_up * 0.9 + wood_sun * 0.25 * sun_), wood_air, 0.25);
		vec3 seen = mix(trees_, mix(sky_rim, sky_top, 1.0 - exp(-r.y * 3.6)), max(wide_, smoothstep(0.15, 0.55, r.y)));
		float gl = pow(max(dot(r, wood_sun_to), 0.0), 300.0);
		seen += wood_sun * sun_ * gl * 0.25;
		vec3 deep = vec3(0.022, 0.026, 0.018) * (wood_up * 0.8 + wood_sun * 0.2 * sun_);
		glow = mix(glow, mix(deep, seen, clamp(f * 1.2 + 0.06, 0.0, 1.0)), water);
		col *= 1.0 - water;
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = glow;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * lit_ * wood_sun;
}
