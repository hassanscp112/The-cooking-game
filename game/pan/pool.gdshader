// Oil in the pan, from a film to a finger deep. You see the iron through it, golden where it is deep; hot oil draws moving streaks,
// and around everything that fries it foams.
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled, specular_disabled, fog_disabled;
uniform vec3 level = vec3(0.0);          // it leans x and z, metres a metre; y: how high over the pan's middle
uniform vec3 tint : source_color = vec3(0.90, 0.66, 0.16);
uniform float cloud = 0.2;
uniform float hot = 0.0;
uniform float water = 0.0;               // 1: it is water or juice, and that boils in big bubbles
uniform vec4 fizz[20];                   // x, z, radius, strength
uniform int fizzes = 0;
uniform float specks = 0.0;              // burnt crumbs that drift in it, 0 to 1
uniform vec4 ring = vec4(0.0, 0.0, 9.0, 0.0);
#include "res://liquid/wet.gdshaderinc"
uniform vec2 wall[8];                    // the inside of the pan from the middle out: how far, how high
varying float high;
varying vec3 at;
varying vec2 p;

float speck(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

/// bubbles in a net of cells: x how much of one is here, y its light
vec2 bubbles(vec2 q, float cell, float fast) {
	vec2 c = floor(q / cell);
	vec2 f = q / cell - c - 0.5;
	float s = speck(c);
	float life = fract(TIME * fast * (0.7 + 0.6 * s) + s * 9.0);
	vec2 off = (vec2(speck(c + 3.7), speck(c + 9.1)) - 0.5) * 0.4;
	float r = 0.46 * smoothstep(0.0, 0.35, life) * step(life, 0.86);
	float d = length(f - off);
	float in_it = 1.0 - smoothstep(r - 0.10, r, d);
	return vec2(in_it, in_it * (smoothstep(r - 0.26, r - 0.06, d) * 0.9 + (1.0 - smoothstep(0.03, 0.13, length(f - off + vec2(0.10, 0.12))))));
}

/// how high the hammered iron is there: the same line as in pool.gd, but for every dot, so that the oil's edge is round
float ground(vec2 q) {
	float r = length(q);
	float y = wall[0].y;
	for (int i = 1; i < 8; i++) {
		y = mix(y, mix(wall[i - 1].y, wall[i].y, clamp((r - wall[i - 1].x) / max(wall[i].x - wall[i - 1].x, 0.0001), 0.0, 1.0)), step(wall[i - 1].x, r));
	}
	return y + 0.00035 * (sin(q.x * 95.0 + 1.3) * sin(q.y * 88.0) + 0.6 * sin(q.x * 53.0 - q.y * 61.0));
}

void vertex() {
	p = VERTEX.xz;
	float y = level.y - level.x * p.x - level.z * p.y;
	float d = length(p - ring.xy) - ring.z * 0.16;
	y += ring.w * 0.0016 * exp(-ring.z * 4.0) * sin(d * 260.0) * exp(-d * d * 1800.0);
	high = y;
	VERTEX.y = max(y, VERTEX.y - 0.0030);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(vec3(level.x, 1.0, level.z));
}

void fragment() {
	float deep = high - ground(p);
	if (deep <= 0.0) {
		discard;
	}
	// hot oil: thin streaks that all run one way, wander and break off
	vec2 q = p * 46.0;
	float bend = q.x + sin(q.y * 0.55 + TIME * 0.45) * 1.5 + sin(q.y * 1.3 - TIME * 0.6) * 0.5;
	float torn = sin(q.y * 0.8 + sin(q.x * 0.7) * 2.0 - TIME * 0.9) * 0.5 + 0.5;
	float streak = smoothstep(0.93, 1.0, sin(bend * 1.15 + TIME * 0.25)) * smoothstep(0.35, 0.8, torn) * hot;
	vec2 wave = vec2(cos(bend * 1.15), cos(q.y * 0.9 - TIME * 0.7)) * (0.006 + 0.022 * hot);
	// what fries
	float foam = 0.0;
	float shine = 0.0;
	for (int i = 0; i < fizzes; i++) {
		vec2 d = p - fizz[i].xy;
		float far = length(d) - fizz[i].z;
		float strong = fizz[i].w * (1.0 - smoothstep(0.0, 0.006 + 0.012 * fizz[i].w + 0.010 * smoothstep(0.002, 0.012, deep), far));
		foam = max(foam, strong);
	}
	if (foam > 0.02) {
		vec2 small = bubbles(p + vec2(0.0, 0.0013), mix(0.0042, 0.0062, water), 2.4);
		vec2 big = bubbles(p * 1.02, mix(0.0085, 0.0125, water), 1.5);
		float s = step(1.0 - foam * 1.05, speck(floor(p / 0.0042) + floor(TIME * 7.0)));
		float t = step(1.0 - foam * 0.7, speck(floor(p / 0.0085) + floor(TIME * 4.0)));
		foam = max(small.x * s * 0.8, big.x * t);
		shine = max(small.y * s, big.y * t);
	}
	vec3 n = normalize(vec3(level.x + wave.x, 1.0, level.z + wave.y));
	n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec4 m = mirror(n, v, 1.0);
	float rim = smoothstep(0.0, 0.0005, deep) * (1.0 - smoothstep(0.0005, 0.0016, deep));      // it stands up a little at its edge
	vec3 c = tint * tint * (0.6 + 0.4 * tint);
	c = mix(c * mix(vec3(1.10, 0.89, 1.0), vec3(1.16, 1.02, 0.95), smoothstep(0.003, 0.012, deep)), c, water);              // on dark iron a pure yellow turns olive, but a finger deep it is gold
	float much = 1.0 - exp(-deep * mix(48.0, 300.0, cloud * water + cloud * 0.4));
	vec3 col = c * mix(1.25, 0.85, much);
	col = mix(col, c * 0.45 + mix(vec3(0.46, 0.35, 0.19), vec3(0.82, 0.70, 0.46), shine), clamp(foam * 0.50 + shine * 0.55, 0.0, 1.0));
	if (specks > 0.01) {                    // black crumbs: they lie a little deeper and drift slowly
		vec2 w = p + vec2(sin(p.y * 40.0 + TIME * 0.30), cos(p.x * 36.0 - TIME * 0.24)) * 0.0035;
		vec2 cell = floor(w / 0.0105);
		vec2 at_ = (cell + 0.5 + (vec2(speck(cell + 1.7), speck(cell + 5.3)) - 0.5) * 0.7) * 0.0105;
		vec2 off = (w - at_) * vec2(1.0, 0.7 + 0.8 * speck(cell + 2.9));
		float crumb = step(speck(cell + 8.1), specks * 0.75) * step(length(off), 0.0010 + 0.0013 * speck(cell));
		col = mix(col, vec3(0.055, 0.030, 0.018), crumb);
		foam = max(foam, crumb * 1.6);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = clamp(col, 0.0, 1.0);
	// one lantern in it, one line where it stands up at the edge, and the streaks
	vec2 away = normalize(((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xz - vec2(0.0)) * -1.0 + vec2(1e-4));
	vec2 side = vec2(-away.y, away.x);
	vec2 d1 = p - away * 0.036 + side * 0.040 - wave * 0.11 + vec2(level.x, level.z) * 0.12;
	d1 = vec2(dot(d1, side) * 0.70, dot(d1, away));
	float lamp = 1.0 - smoothstep(0.0125, 0.0155, length(d1));
	vec2 d2 = p - away * 0.052 - side * 0.046 - wave * 0.15 + vec2(level.x, level.z) * 0.12;
	lamp += 0.45 * (1.0 - smoothstep(0.0045, 0.0070, length(vec2(dot(d2, side) * 0.6, dot(d2, away)))));
	lamp *= 1.0 - 0.7 * clamp(foam, 0.0, 1.0);
	float light = lamp * 0.60 + m.y * m.y * 0.03 + m.z * 0.05 + rim * 0.10 + streak * 0.16 + shine * 0.10;
	EMISSION = vec3(1.0, 0.74, 0.46) * light + col * vec3(1.0, 0.90, 0.70) * 0.12;
	ALPHA = clamp(smoothstep(0.0, 0.0002, deep) * (0.16 + 0.55 * much + lamp * 0.62 + m.y * m.y * 0.10 + rim * 0.16 + streak * 0.22) + foam * 0.35 + shine * 0.3, 0.0, 0.96);
}

void light() {
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(d * 0.75 + 0.25, 0.0, 1.0) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(max(dot(NORMAL, h), 0.0), 90.0) * vec3(0.10, 0.09, 0.08);
}
