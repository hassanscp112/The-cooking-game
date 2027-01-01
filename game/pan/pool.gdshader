// Oil in the pan, from a film to a finger deep. It is clear: the hammered iron lies under it, darker and with a golden light in each dent,
// and only where it is deep it turns gold itself. Hot oil draws moving streaks, and around everything that fries it foams.
// Where it has just run off, the iron stays glossy for a moment.
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled, specular_disabled, fog_disabled;
uniform vec3 level = vec3(0.0);          // it leans x and z, metres a metre; y: how high over the pan's middle
uniform vec3 trail = vec3(0.0);          // the same a moment ago: so far the iron is still wet
uniform vec4 swell = vec4(0.0);          // it piles up in the middle (x) and rolls: how high (y), and which way (z, w)
uniform vec3 tint : source_color = vec3(0.90, 0.66, 0.16);
uniform float cloud = 0.2;
uniform float hot = 0.0;
uniform float water = 0.0;               // 1: it is water or juice, and that boils in big bubbles
uniform vec4 fizz[20];                   // x, z, radius, strength
uniform int fizzes = 0;
uniform float sauce = 0.0;               // 1: tomato that has melted, one can't see through that
uniform float specks = 0.0;              // burnt crumbs that drift in it, 0 to 1
uniform vec4 ring = vec4(0.0, 0.0, 9.0, 0.0);
#include "res://liquid/wet.gdshaderinc"
uniform vec2 wall[8];                    // the inside of the pan from the middle out: how far, how high
varying float high;
varying float film;                      // how high it stood a moment ago
varying vec3 at;
varying vec2 p;

#include "res://pan/iron.gdshaderinc"

/// bubbles in a net of cells, each swells up and bursts, and then another one comes: x how much of one is here, y its light. much: how many cells have one
vec2 bubbles(vec2 q, float cell, float fast, float much) {
	vec2 c = floor(q / cell);
	vec2 f = q / cell - c - 0.5;
	float s = speck(c);
	float age = TIME * fast * (0.7 + 0.6 * s) + s * 9.0;
	float one = speck(c + floor(age) * 3.1);
	float life = fract(age);
	vec2 off = (vec2(speck(c + 3.7), speck(c + 9.1)) - 0.5) * 0.24;
	float r = mix(0.20, 0.37, fract(one * 7.7)) * smoothstep(0.0, 0.35, life) * step(life, 0.86) * step(1.0 - much, one);      // never wider than its cell, or it is cut off there
	float d = length(f - off);
	float in_it = (1.0 - smoothstep(r - 0.10, r + 0.01, d)) * step(0.02, r);
	vec2 up = (f - off) / max(r, 0.05);                                // a little dome of froth: bright where the lantern is, a soft rim, a dot of light
	return vec2(in_it, in_it * (0.34 - 0.30 * dot(up, vec2(0.5, 0.8)) + 0.26 * smoothstep(0.5, 0.95, d / max(r, 0.05)) + 0.8 * (1.0 - smoothstep(0.06, 0.34, length(up + vec2(0.24, 0.36))))));
}

/// how high the hammered iron is there: the same line as in pool.gd, but for every dot, so that the oil's edge is round
float ground(vec2 q) {
	float r = length(q);
	float y = wall[0].y;
	for (int i = 1; i < 8; i++) {
		y = mix(y, mix(wall[i - 1].y, wall[i].y, clamp((r - wall[i - 1].x) / max(wall[i].x - wall[i - 1].x, 0.0001), 0.0, 1.0)), step(wall[i - 1].x, r));
	}
	return y + uneven(q);
}

void vertex() {
	p = VERTEX.xz;
	float y = level.y - level.x * p.x - level.z * p.y;
	float far_ = length(p) / 0.10;
	y += swell.x * (0.55 - far_ * far_);                                                          // up in the middle, down all round, and back
	y += swell.y * sin(dot(p, swell.zw) * 34.0) * (0.4 + 0.6 * far_);                             // one long wave from side to side
	film = trail.y - trail.x * p.x - trail.z * p.y;
	float d = length(p - ring.xy) - ring.z * 0.16;
	y += ring.w * 0.0016 * exp(-ring.z * 4.0) * sin(d * 260.0) * exp(-d * d * 1800.0);
	high = y;
	VERTEX.y = max(y, VERTEX.y + (film > VERTEX.y ? 0.0018 : -0.0030));
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(vec3(level.x, 1.0, level.z));
}

void fragment() {
	float iron = ground(p);
	float near_ = 0.0;
	for (int i = 0; i < fizzes; i++) {          // it gathers at whatever lies in it, and climbs up on it a little
		float far = max(0.0, length(p - fizz[i].xy) - fizz[i].z) / 0.0075;
		near_ = max(near_, exp(-far * far) * smoothstep(0.0, 0.25, fizz[i].w));
	}
	float deep = high - iron + 0.00055 * near_ * smoothstep(-0.0006, 0.0002, high - iron);
	if (deep <= 0.0) {
		float was = film - iron;                // it has run off, and what sticks to the iron still shines
		if (was <= 0.0) {
			discard;
		}
		vec4 d = dents(p);
		float glint = smoothstep(0.14, 0.34, dot(d.xy, normalize(vec2(0.5, 0.8))));
		ALBEDO = mix(vec3(0.115, 0.058, 0.018), tint * tint * vec3(0.75, 0.66, 0.5), glint);
		EMISSION = vec3(1.0, 0.70, 0.34) * (0.012 + glint * 0.10);
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		ALPHA = smoothstep(0.0, 0.0012, was) * (0.55 + 0.35 * glint);
	} else {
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
		vec2 small = bubbles(p + vec2(0.0, 0.0013), mix(0.0036, 0.0058, water), 2.6, min(foam * 1.05, 0.9));
		vec2 big = bubbles(p * 1.02, mix(0.0074, 0.0125, water), 1.7, foam * 0.6);
		foam = max(small.x * 0.8, big.x);
		shine = big.x > 0.5 ? big.y : max(small.y, big.y);
	}
	vec3 n = normalize(vec3(level.x + wave.x, 1.0, level.z + wave.y));
	n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec4 m = mirror(n, v, 1.0);
	float broad = smoothstep(0.11, 0.14, wall[1].x);                    // a flat plate as wide as a tray
	float rim = (1.0 - smoothstep(0.00025, 0.0011, deep)) * (1.0 - 0.7 * broad);                // it stands up a little at its edge
	vec3 c = tint * tint * (0.6 + 0.4 * tint);
	// what lies under it, bent by the waves on top
	vec4 dent = dents(p + wave * 0.10 * smoothstep(0.0, 0.01, deep) + vec2(level.x, level.z) * deep * 0.4);
	float side_light = dot(dent.xy, normalize(vec2(0.5, 0.8))) * 0.38;             // only a hint of the hammer's dents: more of it and the oil lies on cobblestones
	dent.z *= 0.30;
	float glint = 0.5 * smoothstep(-0.05, 0.42, side_light + 0.05 * sin(TIME * 1.3 + dent.w * 40.0) * (0.3 + hot)) ;      // the lantern gathers at one side of each dent
	vec3 below = vec3(0.060, 0.030, 0.013) * (1.0 + 1.1 * side_light) * (1.0 - 0.25 * dent.z);
	// deep gold is a yellow, thin gold on black iron must stay amber, or it turns olive
	float gold = 1.0 - exp(-deep * 190.0);
	vec3 amber = c * mix(vec3(1.12, 1.02, 0.7), vec3(1.10, 1.30, 1.6), gold);
	float much = 1.0 - exp(-deep * mix(48.0, 300.0, max(cloud * water + cloud * 0.4, sauce)));
	vec3 clear = below * mix(vec3(1.0), vec3(1.5, 1.0, 0.4), gold) + amber * (0.46 + 0.58 * gold) * (1.0 + (0.42 * side_light - 0.16 * dent.z) * (1.0 - 0.6 * gold)) + amber * glint * 0.05 * (1.0 - 0.7 * smoothstep(0.004, 0.015, deep));
	float milky = clamp(max(max(water, sauce), cloud * 1.2 - 0.12), 0.0, 1.0);      // water, juice and sauce are not clear
	vec3 col = mix(clear, c * mix(1.25, 0.85, much), milky);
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
	// the lantern in it: a long light that the waves tear into pieces, a small one beside it, a line where it stands up at the edge, and the streaks
	vec2 away = normalize(((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xz) * -1.0 + vec2(1e-4));
	vec2 side = vec2(-away.y, away.x);
	vec2 lean = vec2(level.x, level.z);
	float rough = 0.35 + 0.65 * hot + 3.0 * abs(swell.x) / 0.004 + 3.0 * abs(swell.y) / 0.004;
	vec2 d1 = p - away * 0.030 + side * 0.034 - wave * 0.15 + lean * 0.12;
	d1 = vec2(dot(d1, side), dot(d1, away));
	d1.x += (0.0014 * sin(d1.y * 330.0 + TIME * 1.9) + 0.0008 * sin(d1.y * 710.0 - TIME * 2.7)) * rough;
	float lamp = 1.0 - smoothstep(0.45, 1.05, length(d1 / vec2(0.0072, 0.0190)));
	lamp *= mix(0.45, 1.0, smoothstep(-0.75, 0.15, sin(d1.y * 410.0 + TIME * 1.4 + 1.8 * sin(d1.x * 260.0 - TIME * 0.8)) + 1.1 - 0.6 * min(rough, 1.6)));
	float glow_ = exp(-dot(d1 / vec2(0.020, 0.036), d1 / vec2(0.020, 0.036)));
	vec2 d2 = p - away * 0.044 - side * 0.050 - wave * 0.20 + lean * 0.12;
	d2 = vec2(dot(d2, side), dot(d2, away));
	lamp += 0.50 * (1.0 - smoothstep(0.40, 1.05, length((d2 + vec2(0.0015 * sin(d2.y * 420.0 + TIME * 1.6) * rough, 0.0)) / vec2(0.0045, 0.0120))));
	lamp *= 1.0 - 0.7 * clamp(foam, 0.0, 1.0);
	// what is over the pan lies in it upside down: a bright band across the far half, with a wavy border
	float a_ = dot(p, away) + (0.0042 * sin(dot(p, side) * 80.0 + TIME * 0.9) + 0.0016 * sin(dot(p, side) * 210.0 - TIME * 1.3)) * rough + (wave.x + wave.y) * 0.08 + dot(lean, away) * 0.10;
	float wide = broad;                                                // on that plate that border would be a line from side to side: there it comes softly and in patches
	float patch_ = 0.62 + 0.38 * sin(p.x * 41.0 + sin(p.y * 33.0) * 1.6 + TIME * 0.22) * sin(p.y * 47.0 - sin(p.x * 29.0) * 1.4);
	streak *= 1.0 - 0.6 * wide;
	float sky = mix(smoothstep(0.006, 0.019, a_) * (1.0 - smoothstep(0.052, 0.066, a_)), smoothstep(-0.09, 0.11, a_) * patch_ * 0.9, wide) * (1.0 - 0.8 * clamp(foam, 0.0, 1.0)) * (1.0 - 0.6 * milky);
	float edge_ = rim * (0.35 + 0.65 * smoothstep(-0.2, 0.9, dot(normalize(p + vec2(1e-5)), away)));
	float light = lamp * 0.62 + glow_ * 0.10 * (1.0 - milky) + sky * (0.045 + 0.07 * gold) * (0.75 + 1.1 * glint * (1.0 - gold)) + m.y * m.y * 0.03 + m.z * 0.05 + edge_ * 0.50 + streak * 0.20 + shine * 0.10;
	EMISSION = mix(vec3(1.0, 0.70, 0.36), vec3(1.0, 0.86, 0.62), clamp(lamp, 0.0, 1.0)) * light + col * vec3(1.0, 0.90, 0.70) * 0.14;
	float body = mix(0.34 + 0.42 * gold + 0.14 * near_, 0.16 + 0.55 * much, milky);
	ALPHA = clamp(smoothstep(0.0, mix(0.00016, 0.00110, broad), deep) * (body + lamp * 0.45 + glow_ * 0.12 + sky * 0.05 + m.y * m.y * 0.08 + edge_ * 0.25 + streak * 0.22) + foam * 0.35 + shine * 0.3, 0.0, 0.96);
	}
}

void light() {
	float d = dot(NORMAL, LIGHT);
	vec3 white = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.45, 0.40, 0.15))), 0.35);      // gold in the light of an orange lantern is still gold, not broth
	DIFFUSE_LIGHT += white * ATTENUATION * clamp(d * 0.75 + 0.25, 0.0, 1.0) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(max(dot(NORMAL, h), 0.0), 90.0) * vec3(0.10, 0.09, 0.08);
}
