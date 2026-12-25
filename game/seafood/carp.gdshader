// The big carp, from the moment the knife goes in until it is eaten. How it folds open: fold.gdshaderinc. How it cooks: two small
// pictures that open_carp.gd paints, 24 places along the fish and 16 across, the inside above and the skin below.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://seafood/fold.gdshaderinc"
#include "res://cooking/browning.gdshaderinc"

uniform sampler2D skin : source_color, filter_nearest, repeat_disable;
uniform sampler2D inner : source_color, filter_nearest, repeat_disable;
uniform sampler2D map : filter_nearest, repeat_disable;             // r: seams between the flakes, g: ribs and edges, b: grain
uniform sampler2D fire : filter_linear, repeat_disable;             // r: brown / 1.25, g: wet, b: done / 2
uniform sampler2D spice : filter_linear, repeat_disable;            // r: turmeric, g: tamarind, b: coarse salt, a: herbs
uniform float slit = 0.0;
uniform float flat_ = 0.0;
uniform float curl = 0.0;
uniform float runs = 0.0;                                           // how much fat runs down it
uniform vec2 down = vec2(0.0, 1.0);                                 // which way that is, on the pictures
uniform vec3 warmth = vec3(0.40, 0.205, 0.085);

// for the knife, as in cutting/food.gdshader: a piece's own zero point, a cut that is being made, and where the next one will go
uniform vec3 middle = vec3(0.0);
uniform vec4 blade = vec4(0.0);
uniform vec4 edge = vec4(0.0);
uniform float gape = 0.0;
uniform float gape_most = 0.004;
uniform vec4 mark = vec4(0.0);

varying vec3 place;
varying vec3 how;                                                    // which half; where it is on the pictures, by its place

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	place = p + middle;
	float t = clamp((p.z + middle.z - FRONT) / BODY, 0.0, 1.0);
	if (COLOR.r > 0.99) {                                             // Carp_Open or a piece of it: it lies open already
		how = vec3(place.x < 0.0 ? -1.0 : 1.0, t, clamp(abs(place.x) / 0.15, 0.0, 1.0));
		p = place;
		vec3 m = middle;
		vec3 none = n;
		curled(p, n, curl);
		curled(m, none, curl);
		p -= m;
		if (gape != 0.0) {
			p += blade.xyz * min(max(dot(place, edge.xyz) - edge.w, 0.0) * gape, gape_most);
		}
	} else {
		how = vec3(COLOR.g * 2.0 - 1.0, t, clamp((p.y - COLOR.b * 0.10) / 0.15, 0.0, 1.0));
		unfold(p, n, COLOR, slit, flat_, curl);
		place = p;
	}
	VERTEX = p;
	NORMAL = n;
}

float chance(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c;
	vec2 at;
	bool in_side = UV.x > 1.0;
	float side = how.x < 0.0 ? -1.0 : 1.0;
	float raw_shine = 0.0;
	if (in_side) {
		at = UV - vec2(1.0, 0.0);
		c = texture(inner, at).rgb;
		raw_shine = 0.55;
	} else if (UV.x < 0.0) {                                          // a cut face
		at = vec2(how.y, 0.5 + 0.5 * side * how.z);
		c = texture(inner, vec2(fract(place.x * 4.0 + place.z * 4.0), 0.86 + 0.09 * fract(place.y * 24.0))).rgb * 0.92;
		raw_shine = 0.4;
	} else {
		c = texture(skin, UV).rgb;
		bool fin = UV.x > 0.5 && UV.y > 0.5;
		at = vec2(fin ? how.y : UV.x, 0.5 + 0.5 * side * (fin ? how.z : clamp(1.0 - (UV.y * 256.0 - 2.0) / 124.0, 0.0, 1.0)));
		raw_shine = 0.35;
	}
	vec2 dot_ = (floor(at * 256.0) + 0.5) / 256.0;
	vec3 m = texture(map, in_side || UV.x < 0.0 ? dot_ : vec2(fract(at.x * 1.7), 0.80 + 0.16 * fract(at.y * 3.0))).rgb;
	vec2 cell = vec2(clamp(dot_.x, 0.021, 0.979), clamp(dot_.y, 0.032, 0.968) * 0.5 + (UV.x >= 0.0 && !in_side ? 0.5 : 0.0));
	vec3 f = texture(fire, cell).rgb;
	vec4 s = texture(spice, cell);
	float now = f.r * 1.25;
	float wet = f.g;
	float done = f.b * 2.0;
	float light = dot(c, vec3(0.30, 0.55, 0.15));
	float white = 0.0;
	if (in_side || UV.x < 0.0) {
		// glassy and rosy first, then milky from the edges, with the seams between its flakes opening
		white = smoothstep(0.30, 0.72, done + (m.b - 0.5) * 0.34 + m.r * 0.10);
		vec3 cooked = vec3(0.70, 0.575, 0.42) * clamp(0.42 + light * 1.35, 0.55, 1.12);
		cooked = mix(cooked, vec3(0.62, 0.55, 0.45) * (0.75 + 0.35 * m.b), smoothstep(1.30, 1.75, done));
		c = mix(c * mix(vec3(1.0), vec3(0.92, 0.80, 0.74), smoothstep(0.0, 0.3, done)), cooked, white);
		float gap = m.r * smoothstep(0.62, 1.15, done);
		c = mix(c, c * vec3(0.50, 0.30, 0.15), gap * 0.85);
	} else {
		c = mix(c, mix(c, vec3(light), 0.45) * vec3(0.92, 0.78, 0.58), smoothstep(0.1, 0.8, done) * 0.9);
	}
	float hair = floor(dot_.y * 85.0);                                  // the hairs of the brush, each with more or less on it
	float run = dot_.x * 7.0 + chance(vec2(hair, 1.0)) * 9.0;
	float streak = mix(chance(vec2(hair, floor(run))), chance(vec2(hair, floor(run) + 1.0)), smoothstep(0.0, 1.0, fract(run)));
	c = mix(c, c * vec3(1.02, 0.62, 0.10) + vec3(0.03, 0.012, 0.0), s.r * (0.55 + 0.4 * m.b));
	c = mix(c, vec3(0.105, 0.026, 0.008) * (0.55 + 0.9 * m.b), clamp(s.g * (0.62 + 0.45 * streak), 0.0, 0.93));
	c = browned(c, now, clamp(m.b * 0.75 + m.g * 0.45 - m.r * 0.25, 0.0, 1.0));
	float coal = smoothstep(0.92, 1.12, now);                         // burnt: cracked coal, with a glow deep in the cracks as long as it is hot
	float crack = max(m.r, smoothstep(0.62, 0.35, m.b));
	float flake = chance(floor(dot_ * vec2(46.0, 60.0)));                  // it lies in scales of coal, some of them grey with ash already
	c = mix(c, vec3(0.105, 0.094, 0.090) * (0.30 + 1.5 * m.b) * (0.55 + 0.75 * flake) * (1.0 - 0.75 * crack), coal);
	c = mix(c, vec3(0.34, 0.31, 0.29) * (0.6 + 0.6 * m.b), coal * step(0.88, flake) * smoothstep(1.05, 1.25, now) * 0.7);
	vec3 glow = vec3(0.85, 0.16, 0.02) * coal * m.r * clamp(runs * 1.6, 0.0, 1.0) * (0.45 + 0.35 * sin(TIME * 2.1 + dot_.x * 21.0 + dot_.y * 13.0));
	vec2 grid = floor(dot_ * 128.0);
	float speck = chance(grid);
	if (in_side) {
		float ash = smoothstep(0.75, 1.0, now);
		c = mix(c, vec3(0.72, 0.68, 0.60) * (1.0 - 0.8 * ash), step(1.0 - 0.065 * s.b, speck) * (0.85 - 0.45 * wet));                    // grains of salt
		c = mix(c, vec3(0.045, 0.060, 0.012) * (1.0 - 0.6 * ash), step(1.0 - 0.10 * s.a, chance(grid + 7.0)) * 0.9);     // and bits of herbs
	}
	float shine = max(glaze(now, max(wet, s.g * 0.5 * (1.0 - smoothstep(0.7, 1.0, now)))), raw_shine * (1.0 - white));
	// fat: beads that gather, let go and run down
	if (runs > 0.01 && coal < 0.5) {
		vec2 way = normalize(down);
		vec2 q = vec2(dot(dot_ * vec2(1.0, 0.98), vec2(-way.y, way.x)), dot(dot_, way));
		float row = floor(q.x * 42.0);
		float h = chance(vec2(row, 3.0));
		float k = fract(q.y * 1.3 - TIME * (0.05 + 0.09 * h) + h * 7.0);
		float inside_row = 1.0 - smoothstep(0.20, 0.45, abs(fract(q.x * 42.0) - 0.5));
		float bead = smoothstep(0.90, 0.97, k) * step(k, 0.985) * inside_row * step(h, runs * 0.8);
		float tail = smoothstep(0.35, 0.95, k) * inside_row * step(h, runs * 0.8);
		c = mix(c, c * 0.80 + vec3(0.05, 0.022, 0.004), tail * 0.45);
		c += vec3(0.55, 0.34, 0.13) * bead * 0.8;
		shine = max(shine, tail * 0.9);
	}
	shine *= (1.0 - smoothstep(0.80, 1.02, now)) * (0.35 + 1.0 * m.b);
	if (dot(mark.xyz, mark.xyz) > 0.1) {
		float off = dot(place, mark.xyz) - mark.w;
		c = mix(c, vec3(1.0, 0.90, 0.68), (1.0 - smoothstep(0.75, 1.35, abs(off) / max(fwidth(off), 0.0002))) * 0.8);
	}
	float shade = in_side ? COLOR.a : 1.0;
	ALBEDO = c * mix(shade, 1.0, 0.4 * flat_) * (1.0 - 0.14 * wet);
	SPECULAR = 0.55 * shine;
	ROUGHNESS = 0.40;
	IRRADIANCE = vec4(warmth, 1.0);
	EMISSION = glow;
}
