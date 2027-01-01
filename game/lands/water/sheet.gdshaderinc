// How open water looks: what it mirrors, what one sees in it, light that comes through its crests, foam. For the sheet of the sea (open.gdshader), and later for lakes and rivers that hand in waves of their own.
#include "../light.gdshaderinc"
#include "waves.gdshaderinc"
#include "stir.gdshaderinc"
uniform sampler2D foam_map : filter_linear_mipmap, repeat_enable, hint_default_black;      // lands/sea/foam.png: a torn net, a wider one, rags in the wind, ripples
uniform vec3 top = vec3(0.3);                                 // the sky overhead
uniform vec3 cloud = vec3(0.8);                               // clouds as the hour lights them: their lit side
uniform vec3 under = vec3(0.4);                               // and their belly
uniform float cover = 0.4;                                    // how much of the sky they hide
uniform vec3 deep = vec3(0.018, 0.066, 0.108);                // the light that comes back out of deep water
uniform vec3 airy = vec3(0.13, 0.33, 0.32);                   // and out of water full of small bubbles, where a wave has just broken
uniform vec3 through = vec3(0.07, 0.27, 0.24);                // light that comes through a crest from behind
uniform float ripples = 1.0;                                  // small waves, as far as the wind makes them
uniform vec3 foam_tint = vec3(0.74, 0.79, 0.79);
uniform float froth = 1.0;                                    // how much of the foam one sees
uniform float glitter = 1.0;
uniform float glimmer = 0.0;                                  // sea fire: at night foam lights up by itself, as real water full of tiny living things does
uniform float raining = 0.0;                                  // 0 to 1: rings, and a sea beaten flat and dull

uniform sampler2D skyglass : source_color, filter_linear, repeat_disable, hint_default_black;      // the real sky (skyglass.gd)
uniform mat3 glass_way = mat3(1.0);
uniform vec3 glass_wide = vec3(1.0, 1.0, 0.0);                // z 0: there is none
uniform float painted = 1.0;                                  // 1: laid on in a few clear tones with the marks of a brush, 0: smooth as in a photograph
uniform float weed = 0.0;                                     // rafts of drifting weed: 0 none, 1 many
uniform vec4 dry[12];                                         // hulls: there is no water inside them. Three rows each: from the land's places to the hull's own, where it goes from -1 to 1 along and across, and from 0 (keel) to 1 (rim)
uniform int hulls = 0;
uniform vec4 wake[32];                                        // where something has gone through the water: x, z (of the still water), when, how fast. The newest last. Speed 0: a new line begins
uniform int waked = 0;
uniform vec4 wake_in = vec4(0.0);                             // they all lie in here: x, z, x, z

bool inside(vec3 at) {
	for (int i = 0; i < hulls; i++) {
		vec3 q = vec3(dot(dry[i * 3].xyz, at) + dry[i * 3].w, dot(dry[i * 3 + 1].xyz, at) + dry[i * 3 + 1].w, dot(dry[i * 3 + 2].xyz, at) + dry[i * 3 + 2].w);
		float x = abs(q.x);
		if (x < 0.985 && q.y > 0.0) {                                // a boat's shape: sharp at both ends, and its keel and its rim rise there
			float f = 0.5;
			float s = x;
			for (int j = 0; j < 3; j++) {                              // low down it is shorter than at the rim
				s = min(x / (1.0 - 0.11 * (1.0 - f)), 1.0);
				float keel = 0.10 * s * s + 3.55 * pow(max(s - 0.55, 0.0), 1.7) - 0.06;
				f = clamp((q.y - keel) / (1.0 + 0.80 * pow(s, 2.6) - keel), 0.0, 1.0);
			}
			x = s;
			if (f > 0.0 && x < 0.98 && abs(q.z) < 0.985 * pow(1.0 - pow(x, 2.5), 0.82) * pow(sin(pow(f, 0.74) * 1.5708), 0.72)) {
				return true;
			}
		}
	}
	return false;
}

/// a hull pushes the water away: what would stand over its rim is lower beside it. For the corners of the sheet
vec3 pushed(vec3 at) {
	for (int i = 0; i < hulls; i++) {
		vec3 q = vec3(dot(dry[i * 3].xyz, at) + dry[i * 3].w, dot(dry[i * 3 + 1].xyz, at) + dry[i * 3 + 1].w, dot(dry[i * 3 + 2].xyz, at) + dry[i * 3 + 2].w);
		float near = smoothstep(1.55, 1.12, abs(q.x)) * smoothstep(2.6, 1.45, abs(q.z));
		at.y -= max(q.y - 0.74, 0.0) / length(dry[i * 3 + 1].xyz) * near;
	}
	return at;
}

/// foam where a boat has gone: x: a churned band behind it that lies long, y: the two waves that run off to the sides
vec2 waking(vec2 p) {
	vec2 o = vec2(0.0);
	if (waked < 2 || p.x < wake_in.x || p.y < wake_in.y || p.x > wake_in.z || p.y > wake_in.w) {
		return o;
	}
	for (int i = 1; i < waked; i++) {
		vec4 a = wake[i - 1];
		vec4 b = wake[i];
		if (b.w <= 0.0) {
			continue;
		}
		vec2 d = b.xy - a.xy;
		float f = clamp(dot(p - a.xy, d) / max(dot(d, d), 1e-4), 0.0, 1.0);
		float off = distance(p, a.xy + d * f);
		float age = clock - mix(a.z, b.z, f);
		float fast = b.w;
		float hard = smoothstep(0.5, 4.0, fast);
		o.x = max(o.x, smoothstep(0.75 + 0.16 * age, 0.10, off) * exp(-age * 0.16) * hard);
		float arm = 0.55 + age * min(fast, 5.0) * 0.30;
		o.y = max(o.y, exp(-pow((off - arm) / (0.16 + 0.05 * age), 2.0)) * exp(-age * 0.42) * hard);
	}
	return o;
}

/// rafts of weed that has torn loose somewhere and drifts along the wind in rows
float weed_at(vec2 p, float dot_) {
	vec2 q = vec2(dot(p, wind_to), dot(p, vec2(-wind_to.y, wind_to.x)));
	float where = textureLod(drifting, q * vec2(0.0016, 0.0063) + 0.4, 0.0).r;
	float on = smoothstep(0.70, 0.86, where) * weed * smoothstep(0.36, 0.60, textureLod(drifting, q * 0.031, 0.0).r);
	if (on <= 0.0) {
		return 0.0;
	}
	float n = textureLod(foam_map, q * vec2(0.11, 0.16), max(log2(dot_ * 0.16 * 256.0), 0.0)).r * 0.6 + textureLod(foam_map, q * 0.47, max(log2(dot_ * 0.47 * 256.0), 0.0)).r * 0.4;
	return step(1.0 - on * 0.62, n) * smoothstep(2.5, 0.6, dot_);
}

/// x in so many clear tones. Their edges are not lines but brush marks (hair: 0 to 1 from a picture of strokes); far away, where no mark can be seen, it goes over softly
float toned(float x, float many_, float hair, float dot__) {
	float y = x * many_;
	float f = fract(y);
	float edge = mix(hair, 0.5, smoothstep(0.5, 2.2, dot__));
	float soft = 0.05 + 0.4 * smoothstep(0.2, 2.0, dot__);
	return mix(x, (floor(y) + smoothstep(edge - soft, edge + soft, f)) / many_, painted);
}

/// the net of foam: 0 to 1, where c (how much of it there is) is higher than 1 - this, it is white. y: its grain, z: the finest grain
vec3 lace(vec2 q, float c, float lod, float close) {
	float a = textureLod(foam_map, q * 0.19, max(lod - 2.4, 0.0)).r;
	float b = textureLod(foam_map, q * 0.057, max(lod - 4.1, 0.0)).g;
	float n = mix(b, a, smoothstep(0.10, 0.60, c));
	float fine = 0.5;
	if (close > 0.0) {
		fine = textureLod(foam_map, q * 0.83 + 0.31, max(lod - 0.3, 0.0)).r;
		n = mix(n, n * 0.72 + fine * 0.28, close);
	}
	return vec3(n, a, fine);
}

vec3 sky_in(vec3 way) {
	float to_sun = max(dot(way, sun_to), 0.0);
	vec3 c = mix(air + air_glow * pow(to_sun, 4.0), top, pow(clamp(way.y / 0.8, 0.0, 1.0), 0.55));
	float heap = textureLod(drifting, way.xz / (way.y + 0.22) * 0.16 + clouds.zw * 0.2, 0.0).r;
	float there = smoothstep(0.78 - cover * 0.6, 0.98 - cover * 0.6, heap) * smoothstep(0.02, 0.25, way.y);
	c = mix(c, mix(under, cloud, 0.35 + 0.3 * to_sun), there * 0.8);
	if (glass_wide.z > 0.5) {
		vec3 v = transpose(glass_way) * way;
		vec2 q = v.xy / max(-v.z, 0.01) / glass_wide.xy;
		float in_ = smoothstep(1.0, 0.85, max(abs(q.x), abs(q.y))) * step(0.05, -v.z);
		if (in_ > 0.0) {
			c = mix(c, textureLod(skyglass, vec2(0.5 + q.x * 0.5, 0.5 - q.y * 0.5), 0.0).rgb, in_);
		}
	}
	return c;
}

/// ripples the wind draws on the waves, in three sizes, each only as long as it is bigger than a dot
vec2 ripple(vec2 p, float dot_, float gust, out float lost) {
	vec2 r = vec2(0.0);
	lost = 0.0;
	float much = ripples * (0.006 + 0.0072 * min(wind, 16.0)) * mix(0.35, 1.45, gust);
	vec2 side = vec2(-wind_to.y, wind_to.x);
	for (int i = 0; i < 3; i++) {
		float size = i == 0 ? 0.043 : (i == 1 ? 0.137 : 0.47);     // 1 / m: pictures of 23, 7 and 2 m
		float keep = smoothstep(0.34, 0.12, dot_ * size * 7.0);
		lost += (1.0 - keep) * much * much * 0.30;
		if (keep > 0.0) {
			float turn = i == 0 ? 0.35 : (i == 1 ? -0.42 : 0.12);
			vec2 d = wind_to * cos(turn) + side * sin(turn);
			vec2 q = vec2(dot(p, d) * 1.35, dot(p, vec2(-d.y, d.x)) * 0.75) * size - vec2(clock * size * sqrt(0.55 / size), 0.0) + float(i) * 0.37;
			float e = 0.010;
			float h = textureLod(foam_map, q, 0.0).a;
			vec2 s = vec2(textureLod(foam_map, q + vec2(e, 0.0), 0.0).a - h, textureLod(foam_map, q + vec2(0.0, e), 0.0).a - h) / e;
			r += (d * s.x + vec2(-d.y, d.x) * s.y) * keep * much * 0.55;
		}
	}
	lost = sqrt(lost);
	return r;
}

/// rings of raindrops: each spot of a net has one, that spreads and goes
vec2 rings(vec2 p, float dot_) {
	vec2 r = vec2(0.0);
	float keep = raining * smoothstep(0.10, 0.03, dot_);
	if (keep <= 0.0) {
		return r;
	}
	for (int i = 0; i < 2; i++) {
		vec2 q = p * (i == 0 ? 2.3 : 3.7) + float(i) * 5.3;
		vec2 c = floor(q);
		float t = clock * 1.7 + rnd(c) * 9.0;
		vec2 mid = c + 0.25 + 0.5 * vec2(rnd(c + floor(t) * 3.0), rnd(c + 17.0 + floor(t) * 5.0));
		vec2 to = q - mid;
		float d = length(to);
		float age = fract(t);
		float on = exp(-pow((d - age * 0.45) * 16.0, 2.0)) * (1.0 - age) * step(rnd(c + floor(t) * 7.0 + 3.0), raining);
		r += to / max(d, 0.02) * on * 0.55 * keep;
	}
	return r;
}

/// p: which bit of water this is, at: where it is now, high: how far over the still water. gives the colour, before the air between it and the eye; a: how much foam lies there
vec4 open_water(vec2 p, vec3 at, vec3 eye) {
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float dot_ = max(length(dFdx(p)), length(dFdy(p)));        // how much water lies in one dot of the picture
	float narrow = max(min(length(dFdx(p)), length(dFdy(p))), 0.004);
	float gust = smoothstep(0.30, 0.70, textureLod(drifting, p * 0.0019 - wind_to * clock * 0.011, 0.0).r * 0.6 + textureLod(drifting, p * 0.0083 - wind_to * clock * 0.031, 0.0).r * 0.4);
	float tight;
	float lost;
	vec3 face = facing(p, dot_ * 2.2, tight, lost);
	float lost_;
	vec2 lean = ripple(p, dot_, gust, lost_) + rings(at.xz, dot_) + stirred_lean(p);
	float churned = stirred(p).y;
	vec3 calm = normalize(face - vec3(lean.x, 0.0, lean.y) * mix(1.0, 0.45, painted * smoothstep(3.0, 8.0, wind)));      // what the big strokes follow
	face = normalize(face - vec3(lean.x, 0.0, lean.y));
	float rough = sqrt(lost * lost + lost_ * lost_) + 0.012;
	float free = sun_free(at, max(at.y, 0.0));
	float high = at.y;

	// ------------------------------------------------ foam: a crest that is squeezed too much falls over, and what it leaves stays on that bit of water while the wave runs on
	float least = max(7.0, dot_ * 2.0);
	float fresh = 0.0;
	float old = 0.0;
	float storm = 1.0 + 0.24 * smoothstep(11.0, 23.0, wind);      // in a gale the crests are blown over before they would fall by themselves
	for (int i = 0; i < 5; i++) {
		float ago = i == 0 ? 0.0 : (i == 1 ? 0.7 : (i == 2 ? 1.7 : (i == 3 ? 3.4 : 6.0)));
		float s = squeezed(p, ago, least) / breaks_at * storm;
		fresh = max(fresh, smoothstep(0.92, 1.18, s) * exp(-ago * 1.5));
		old = max(old, smoothstep(0.86, 1.16, s) * exp(-ago * 0.30));
	}
	float seen = smoothstep(26.0, 6.0, least);                   // far out one dot holds many crests: there it is only a share of white
	float gale = smoothstep(11.0, 24.0, wind);
	float along = dot(p, wind_to);
	float across = dot(p, vec2(-wind_to.y, wind_to.x));
	float bend = (textureLod(drifting, p * 0.0041, 0.0).r - 0.5) * 26.0;
	float rows = textureLod(foam_map, vec2(along * 0.0040 - clock * 0.004, (across + bend) * 0.021), max(log2(dot_ * 0.021 * 256.0), 0.0)).b;
	rows = rows * 0.65 + 0.35 * textureLod(foam_map, vec2(along * 0.013 + 0.3, (across + bend * 0.6) * 0.074), max(log2(dot_ * 0.074 * 256.0), 0.0)).b;
	float spills = 0.0;                                          // white water that runs down the face in front of a falling crest
	if (dot_ < 1.2) {
		for (int i = 1; i < 3; i++) {
			float s = squeezed(p - wind_to * float(i) * (0.6 + tense * 9.0), 0.0, max(least, 11.0)) / breaks_at * storm;
			spills = max(spills, smoothstep(0.90, 1.22, s) * (1.0 - 0.3 * float(i)));
		}
	}
	fresh = max(fresh, spills * 0.9);
	float c = fresh * 0.50 + old * 0.44;
	c = mix(gale * 0.12, c, seen);
	c = max(c, gale * smoothstep(0.66 - 0.16 * gale, 1.0, rows) * 0.50);
	fresh = max(fresh, churned * churned * 0.5);
	old = max(old, churned);
	c = max(c, churned * 0.62);
	vec2 gone = waking(p) * (1.0 - step(0.5, stir_at.w) * smoothstep(26.0, 20.0, max(abs(p.x - stir_at.x - 32.0), abs(p.y - stir_at.y - 32.0))));      // near the eye the water works it out itself
	if (gone.x > 0.0) {                                        // torn, and in clouds: churned water is never a clean band
		float torn = textureLod(foam_map, p * 0.10 + 0.2, max(log2(dot_ * 0.10 * 256.0), 0.0)).g * 0.6 + textureLod(drifting, p * 0.045, 0.0).r * 0.7;
		gone.x *= smoothstep(0.85 - 0.75 * gone.x, 1.10 - 0.45 * gone.x, torn);
	}
	fresh = max(fresh, gone.x * 0.9);
	old = max(old, gone.x);
	c = max(c, max(gone.x * 0.62, gone.y * 0.55));
	c = clamp(c * froth, 0.0, 0.86) * (1.0 - 0.45 * raining);

	// ------------------------------------------------ into it
	vec3 light = from_sky(face) + from_sun(vec3(0.0, 1.0, 0.0), free);
	vec2 strokes = vec2(across + bend * 0.4, along * 3.2 - clock * 0.5);      // the brush goes along the crests
	float hair = textureLod(foam_map, strokes * 0.018, max(log2(dot_ * 0.058 * 256.0), 0.0)).a * 0.6 + textureLod(foam_map, strokes * 0.055 + 0.3, max(log2(dot_ * 0.18 * 256.0), 0.0)).a * 0.4;
	hair = clamp((hair - 0.5) * 2.2 + 0.5, 0.06, 0.94);
	float stands = clamp(high / max(tense * 26.0, 0.3), -1.0, 1.0);      // -1 in a hollow, 1 on a crest: down there one sees less sky
	float down = max(-look.y, 0.0);
	vec2 flat_look = normalize(look.xz + 1e-5);
	float crest = smoothstep(-0.2, 1.0, high / max(tense * 14.0, 0.25));
	float steep = smoothstep(0.02, 0.42, -dot(face.xz, flat_look));      // the side that looks towards the eye
	float behind = pow(max(dot(flat_look, normalize(sun_to.xz + 1e-5)), 0.0), 2.0) * smoothstep(0.85, 0.08, sun_to.y);
	float lit_ = toned(clamp(0.5 + 0.5 * stands + (face.y - 0.97) * 1.5, 0.0, 1.0), 4.0, hair, dot_);      // how light the body of the wave is: four tones from the hollow to the crest
	vec3 body = deep * light * (0.62 + 0.62 * lit_ + 0.35 * down);
	float glows = toned(clamp(crest * steep, 0.0, 1.0), 3.0, hair, dot_);
	body += through * (sun_light * free * (behind * 0.85 + 0.10) + light * 0.26) * glows;
	body += through * light * 0.10 * toned(crest, 3.0, hair, dot_);
	float milk = clamp(old * 0.55 * seen + fresh * 0.25, 0.0, 0.7);
	body = mix(body, airy * light, toned(milk / 0.7, 4.0, hair, dot_) * 0.7);

	// ------------------------------------------------ what it mirrors
	vec3 back = reflect(look, calm);
	back.y = abs(back.y) + rough * 0.45;                          // of a rough sea far away one sees mostly the sides that lean this way, and they mirror the higher sky
	back = normalize(back);
	float graze = pow(1.0 - clamp(max(dot(-look, calm), 0.0) + rough * 0.75, 0.0, 1.0), 5.0);
	float much = 0.02 + 0.98 * toned(graze, 5.0, hair, dot_);
	vec3 col = mix(body, sky_in(back) * (1.0 + 0.16 * min(stands, 0.0)), much);

	// ------------------------------------------------ the sun's way over it: single lights that come and go, each as big as a dot of the picture
	vec3 half_ = normalize(sun_to - look);
	vec2 off = half_.xz / max(half_.y, 0.05) - face.xz / max(face.y, 0.2);
	float wide = rough + 0.030 + 0.0035 * min(wind, 14.0);
	float share = exp(-dot(off, off) / (2.0 * wide * wide)) * glitter * smoothstep(-0.02, 0.05, sun_to.y);
	if (share > 0.01) {
		float thin = max(narrow, 0.02);
		float turn = floor(atan(flat_look.y, flat_look.x) * 2.5465 + 0.5) / 2.5465;
		vec2 ahead = vec2(cos(turn), sin(turn));
		vec2 cell = floor(vec2(dot(at.xz, ahead) * 1.6, dot(at.xz, vec2(-ahead.y, ahead.x)) * mix(1.0, 0.22, painted)) * exp2(floor(log2(0.9 / thin))));      // short level strokes, as a brush sets them
		float t = clock * 3.1 + rnd(cell) * 7.0;
		float lucky = rnd(cell + floor(t) * vec2(17.0, 31.0));
		float strong = 0.05 + 0.95 * pow(1.0 - max(dot(half_, -look), 0.0), 3.0);
		col += sun_light * free * (step(1.0 - share * share * mix(0.34, 0.16, smoothstep(0.4, 1.6, dot_)), lucky) * mix(0.45, 0.95, strong) + share * mix(0.05, 0.24, strong));
	}

	// ------------------------------------------------ a lamp or a fire near the water: a broken trail of its light towards the eye
	if (fire_light.r > 0.0) {
		vec3 to = fire_at - at;
		float near = length(to);
		if (near < 45.0) {
			vec3 mid = normalize(to / near - look);
			vec2 miss = mid.xz / max(mid.y, 0.05) - face.xz / max(face.y, 0.2);
			float w = rough + 0.05;
			col += fire_light * exp(-dot(miss, miss) / (2.0 * w * w)) * (0.25 + 1.3 * pow(1.0 - max(dot(mid, -look), 0.0), 3.0)) * smoothstep(45.0, 8.0, near) * 1.6;
			col += from_fire(at, face) * vec3(0.020, 0.060, 0.050);
		}
	}

	// ------------------------------------------------ and the foam on top
	float on = 0.0;
	if (c > 0.01) {
		vec2 q = p - wind_to * clock * wind * 0.012;
		q += (vec2(textureLod(foam_map, q.yx * 0.045 + clock * 0.004, 0.0).a, textureLod(foam_map, q * 0.045 + 0.5, 0.0).a) - 0.5) * 3.0;
		float lod = log2(max(dot_ * 256.0, 1.0));
		float close = smoothstep(0.12, 0.025, dot_);
		vec3 net = lace(q, c, lod, close);
		float a = net.y;
		float fine = net.z;
		float soft = clamp(dot_ * 0.30, 0.04, 1.2);
		float blur = smoothstep(0.7, 3.0, dot_);
		on = smoothstep(1.0 - c - soft * 0.5, 1.0 - c + soft * 0.5, mix(net.x, 0.5, blur * 0.65)) * mix(1.0, c + 0.15, blur);
		on = floor(clamp(on, 0.0, 1.0) * 3.0 + 0.5) / 3.0;
		if (painted > 0.0 && blur < 0.5) {                          // foam lies on top of the water: a little under it lies its shadow, as painters draw it
			vec2 shade = (sun_to.xz / max(sun_to.y, 0.35) + look.xz / max(down, 0.30)) * 0.16;
			float under_it = step(1.0 - c, lace(q + shade, c, lod, close).x) * (1.0 - on);
			col *= 1.0 - 0.38 * painted * under_it * (1.0 - blur * 2.0);
		}
		vec3 up_ = normalize(face + vec3(0.0, 0.5, 0.0));
		vec3 white = foam_tint * (from_sky(up_) + from_sun(up_, free) * 0.9 + from_fire(at, up_)) * mix(0.74, 1.05, a) * mix(1.0, 0.78 + 0.40 * fine, close) * mix(0.80, 1.0, smoothstep(0.2, 0.8, c));
		col = mix(col, white, on * 0.93);
	}
	float raft = weed > 0.0 ? weed_at(p, dot_) : 0.0;
	if (raft > 0.0) {
		float leaf = textureLod(foam_map, p * 1.7, 0.0).r;
		col = mix(vec3(0.050, 0.052, 0.026), vec3(0.115, 0.100, 0.042), step(0.5, leaf)) * (from_sky(face) + from_sun(face, free));
	}
	col += vec3(0.05, 0.42, 0.55) * glimmer * (on * fresh * 1.3 + fresh * 0.25);
	return vec4(col, on);
}
