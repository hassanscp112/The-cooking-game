// How open water looks: what it mirrors, what one sees in it, light that comes through its crests, foam. For the sheet of the sea (open.gdshader), and later for lakes and rivers that hand in waves of their own.
#include "../light.gdshaderinc"
#include "waves.gdshaderinc"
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

vec3 sky_in(vec3 way) {
	float to_sun = max(dot(way, sun_to), 0.0);
	vec3 c = mix(air + air_glow * pow(to_sun, 4.0), top, pow(clamp(way.y / 0.8, 0.0, 1.0), 0.55));
	float heap = textureLod(drifting, way.xz / (way.y + 0.22) * 0.16 + clouds.zw * 0.2, 0.0).r;
	float there = smoothstep(0.78 - cover * 0.6, 0.98 - cover * 0.6, heap) * smoothstep(0.02, 0.25, way.y);
	return mix(c, mix(under, cloud, 0.35 + 0.3 * to_sun), there * 0.8);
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
	vec2 lean = ripple(p, dot_, gust, lost_) + rings(at.xz, dot_);
	face = normalize(face - vec3(lean.x, 0.0, lean.y));
	float rough = sqrt(lost * lost + lost_ * lost_) + 0.012;
	float free = sun_free(at, max(at.y, 0.0));
	float high = at.y;

	// ------------------------------------------------ foam: a crest that is squeezed too much falls over, and what it leaves stays on that bit of water while the wave runs on
	float least = max(7.0, dot_ * 2.0);
	float fresh = 0.0;
	float old = 0.0;
	for (int i = 0; i < 5; i++) {
		float ago = i == 0 ? 0.0 : (i == 1 ? 0.7 : (i == 2 ? 1.7 : (i == 3 ? 3.4 : 6.0)));
		float s = squeezed(p, ago, least) / breaks_at;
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
	float c = fresh * 0.42 + old * 0.46;
	c = mix(gale * 0.12, c, seen);
	c = max(c, gale * smoothstep(0.66 - 0.16 * gale, 1.0, rows) * 0.50);
	c = clamp(c * froth, 0.0, 0.86) * (1.0 - 0.45 * raining);

	// ------------------------------------------------ into it
	vec3 light = from_sky(face) + from_sun(vec3(0.0, 1.0, 0.0), free);
	float stands = clamp(high / max(tense * 26.0, 0.3), -1.0, 1.0);      // -1 in a hollow, 1 on a crest: down there one sees less sky
	light *= 1.0 + 0.22 * stands;
	float down = max(-look.y, 0.0);
	vec3 body = deep * light * (0.80 + 0.35 * down);
	float crest = smoothstep(-0.2, 1.0, high / max(tense * 14.0, 0.25));
	vec2 flat_look = normalize(look.xz + 1e-5);
	float behind = pow(max(dot(flat_look, normalize(sun_to.xz + 1e-5)), 0.0), 2.0) * smoothstep(0.85, 0.08, sun_to.y);
	float steep = smoothstep(0.02, 0.42, -dot(face.xz, flat_look));      // the side that looks towards the eye
	body += through * (sun_light * free * behind * 0.80 + light * 0.24) * crest * steep;
	body += through * light * 0.10 * crest;
	body = mix(body, airy * light, clamp(old * 0.55 * seen + fresh * 0.25, 0.0, 0.7));

	// ------------------------------------------------ what it mirrors
	vec3 back = reflect(look, face);
	back.y = abs(back.y) + rough * 0.45;                          // of a rough sea far away one sees mostly the sides that lean this way, and they mirror the higher sky
	back = normalize(back);
	float graze = pow(1.0 - clamp(max(dot(-look, face), 0.0) + rough * 0.75, 0.0, 1.0), 5.0);
	float much = 0.02 + 0.98 * graze;
	vec3 col = mix(body, sky_in(back) * (1.0 + 0.16 * min(stands, 0.0)), much);

	// ------------------------------------------------ the sun's way over it: single lights that come and go, each as big as a dot of the picture
	vec3 half_ = normalize(sun_to - look);
	vec2 off = half_.xz / max(half_.y, 0.05) - face.xz / max(face.y, 0.2);
	float wide = rough + 0.030 + 0.0035 * min(wind, 14.0);
	float share = exp(-dot(off, off) / (2.0 * wide * wide)) * glitter * smoothstep(-0.02, 0.05, sun_to.y);
	if (share > 0.01) {
		float thin = max(narrow, 0.02);
		vec2 cell = floor(at.xz * exp2(floor(log2(0.9 / thin))));
		float t = clock * 3.1 + rnd(cell) * 7.0;
		float lucky = rnd(cell + floor(t) * vec2(17.0, 31.0));
		float strong = 0.05 + 0.95 * pow(1.0 - max(dot(half_, -look), 0.0), 3.0);
		col += sun_light * free * (step(1.0 - share * share * mix(0.34, 0.16, smoothstep(0.4, 1.6, dot_)), lucky) * mix(0.45, 0.95, strong) + share * mix(0.05, 0.24, strong));
	}

	// ------------------------------------------------ and the foam on top
	float on = 0.0;
	if (c > 0.01) {
		vec2 q = p - wind_to * clock * wind * 0.012;
		q += (vec2(textureLod(foam_map, q.yx * 0.045 + clock * 0.004, 0.0).a, textureLod(foam_map, q * 0.045 + 0.5, 0.0).a) - 0.5) * 3.0;
		float lod = log2(max(dot_ * 256.0, 1.0));
		float a = textureLod(foam_map, q * 0.19, max(lod - 2.4, 0.0)).r;
		float b = textureLod(foam_map, q * 0.057, max(lod - 4.1, 0.0)).g;
		float n = mix(b, a, smoothstep(0.10, 0.60, c));
		float close = smoothstep(0.12, 0.025, dot_);
		float fine = 0.5;
		if (close > 0.0) {
			fine = textureLod(foam_map, q * 0.83 + 0.31, max(lod - 0.3, 0.0)).r;
			n = mix(n, n * 0.62 + fine * 0.38, close);
		}
		float soft = clamp(dot_ * 0.30, 0.04, 1.2);
		float blur = smoothstep(0.7, 3.0, dot_);
		on = smoothstep(1.0 - c - soft * 0.5, 1.0 - c + soft * 0.5, mix(n, 0.5, blur * 0.65)) * mix(1.0, c + 0.15, blur);
		on = floor(clamp(on, 0.0, 1.0) * 5.0 + 0.5) / 5.0;
		vec3 up_ = normalize(face + vec3(0.0, 0.5, 0.0));
		vec3 white = foam_tint * (from_sky(up_) + from_sun(up_, free) * 0.9) * mix(0.74, 1.05, a) * mix(1.0, 0.78 + 0.40 * fine, close) * mix(0.80, 1.0, smoothstep(0.2, 0.8, c));
		col = mix(col, white, on * 0.93);
	}
	col += vec3(0.05, 0.42, 0.55) * glimmer * (on * fresh * 1.3 + fresh * 0.25);
	return vec4(col, on);
}
