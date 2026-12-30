// The sea as one sheet that goes with the eye. sea.gdshader: one sees through it where it is shallow, and it gets no ink. thick.gdshader: a dark sea whose crests get ink lines.
#include "../light.gdshaderinc"
#include "sea.gdshaderinc"
uniform sampler2D foam_map : filter_linear_mipmap, repeat_enable, hint_default_black;      // foam.png: a torn net, a wider one, rags in the wind, ripples
uniform vec3 top = vec3(0.3);                                 // the sky overhead
uniform float level = -1e6;
uniform vec3 deep = vec3(0.035, 0.085, 0.095);                // looking down into it where one sees no ground
uniform vec3 shoal = vec3(0.12, 0.24, 0.22);                  // and where the ground is near
uniform vec2 shoals = vec2(1.0, 9.0);                         // from which depth to which the one turns into the other
uniform float clear = 1.4;                                    // metres one sees into it
uniform vec3 through = vec3(0.10, 0.30, 0.24);                // light that comes through a crest from behind
uniform float grey = 0.3;                                     // how much cloud lies in what it mirrors
uniform vec3 grey_tint = vec3(0.62, 0.66, 0.70);
uniform float ripples = 0.10;                                 // how steep the small ones are that the wind makes
uniform float white = 0.4;                                    // how many crests break in the wind
uniform float froth = 1.0;                                    // how much foam lies along the shore
uniform float spread = 1.0;                                   // and how far out it reaches
uniform vec3 foam_tint = vec3(0.60, 0.65, 0.65);
uniform float glitter = 1.0;
uniform float ends = -3.0;                                    // where the ground stands higher than this over the sea there is no sheet: a beach has its own wash (-0.0)
uniform float flat_far = 340.0;                               // metres from where on the sheet itself is flat, and waves are only painted
varying vec3 at;
varying float lift;
varying vec2 tilt;

vec2 bend_at(vec2 p, vec4 s) {
	return clamp(vec2(shore_at(p + vec2(5.0, 0.0)).z - s.z, shore_at(p + vec2(0.0, 5.0)).z - s.z) / 5.0, vec2(-1.6), vec2(1.6));
}

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	float d = distance(at.xz, (CAMERA_POSITION_WORLD.xz - land_at.xz));
	float on = 1.0 - smoothstep(flat_far * 0.45, flat_far, d);
	lift = 0.0;
	tilt = vec2(0.0);
	if (on > 0.0) {
		float fine = mix(1.0, 4.0, smoothstep(190.0, 60.0, d));
		vec4 s = shore_at(at.xz + UV2);
		vec3 w = swell_at(at.xz + UV2, s, bend_at(at.xz + UV2, s), fine);
		if (dot(UV2, UV2) > 0.0) {                             // at the edge towards a wider mesh a corner lies in the middle of its two neighbours, or there would be a gap
			vec4 z = shore_at(at.xz - UV2);
			w = (w + swell_at(at.xz - UV2, z, bend_at(at.xz - UV2, z), fine)) * 0.5;
		}
		lift = w.x * on;
		at.y += lift;
	}
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

vec3 sky_in(vec3 way) {
	vec3 c = mix(air + air_glow * pow(max(dot(way, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, way.y));
	return mix(c, grey_tint * sky_up, grey);
}

vec4 water(vec3 eye) {
	vec4 s = shore_at(at.xz);
	if (s.x < ends) {
		discard;
	}
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float dot_ = max(length(dFdx(at.xz)), length(dFdy(at.xz)));            // how much water lies in one dot of the picture
	vec2 bend = bend_at(at.xz, s);
	float k = TAU / long_;
	float fine = clamp(4.0 - 1.35 * max(log2(dot_ / (long_ * 0.045)), 0.0), 0.0, 4.0);
	vec3 w = swell_at(at.xz, s, bend, fine);
	float seen = clamp(fine, 0.0, 1.0);
	// ripples, in three sizes, each only as long as it is bigger than a dot
	vec2 wind = comes;
	float gust = textureLod(drifting, at.xz * 0.0031 - wind * clock * 0.006, 0.0).r;
	vec2 rp = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		float size = i == 0 ? 0.021 : (i == 1 ? 0.067 : 0.23);
		float keep = smoothstep(0.30, 0.10, dot_ * size);
		if (keep > 0.0) {
			vec2 q = at.xz * size - wind * clock * size * (i == 0 ? 2.6 : (i == 1 ? 1.7 : 0.9)) + float(i) * 0.37;
			float e = 0.012;
			float h = textureLod(foam_map, q, 0.0).a;
			rp += vec2(textureLod(foam_map, q + vec2(e, 0.0), 0.0).a - h, textureLod(foam_map, q + vec2(0.0, e), 0.0).a - h) / e * keep * (i == 0 ? 0.75 : (i == 1 ? 0.55 : 0.40));
		}
	}
	rp *= ripples * (0.45 + 1.1 * smoothstep(0.35, 0.65, gust)) * mix(0.35, 1.0, s.w);
	vec2 lean = w.yz + rp;
	vec3 face = normalize(vec3(-lean.x, 1.0, -lean.y));
	float free = sun_free(at, max(lift, 0.0));
	vec3 light = from_sky(face) + from_sun(face, free);
	// into the water
	float d = max(s.x + lift, 0.0);
	float dull = smoothstep(shoals.x, shoals.y, d);
	vec3 body = mix(shoal, deep, dull) * light;
	float crest = clamp((w.x * seen) / (high * 0.6) + 0.1, 0.0, 1.0);
	float behind = pow(max(dot(normalize(look.xz + 1e-4), normalize(sun_to.xz + 1e-4)), 0.0), 2.0) * smoothstep(0.75, 0.1, sun_to.y);
	body += through * (sun_light * free * behind * 1.6 + sky_up * 0.25) * crest * crest * smoothstep(-0.02, 0.18, dot(lean, normalize(look.xz + 1e-4)) * 1.0) * seen;
	body += through * crest * crest * 0.18 * light * seen;
	// what it mirrors
	vec3 back = reflect(look, face);
	back.y = abs(back.y);
	float rough = 0.05 + 0.10 * ripples * 5.0 + 0.10 * (1.0 - seen) * clamp(high, 0.0, 2.0);
	float graze = pow(1.0 - clamp(max(dot(-look, face), 0.0) + rough, 0.0, 1.0), 5.0);
	float much = 0.02 + 0.98 * graze;
	vec3 col = mix(body, sky_in(back), much * mix(0.72, 1.0, smoothstep(0.3, 0.7, gust)));
	// the sun's way over it: single lights that come and go, each as big as a dot of the picture
	vec3 half_ = normalize(sun_to - look);
	float lies = length(half_.xz + face.xz * 0.35) / max(half_.y, 0.05);
	float wide = 0.045 + ripples * 0.95 + 0.05 * high * (1.0 - seen);
	float share = exp(-lies * lies / (2.0 * wide * wide)) * glitter;
	if (share > 0.01) {
		float thin = max(min(length(dFdx(at.xz)), length(dFdy(at.xz))), 0.02);      // far out a dot is long but narrow: a light must not be wider than one
		vec2 cell = floor(at.xz * exp2(floor(log2(0.9 / thin))));
		float t = clock * 2.6 + rnd(cell) * 7.0;
		float lucky = rnd(cell + floor(t) * vec2(17.0, 31.0));
		col += sun_light * free * (step(1.0 - share * share * mix(0.40, 0.16, smoothstep(0.4, 1.6, dot_)), lucky) * 0.80 + share * 0.20);
	}
	// foam
	float along = dot(at.xz, comes) + s.z;
	float big = sets(along) * s.w;
	float ago = since_crest(at.xz, s);                         // 0: the crest is here
	float fresh = exp(-ago * 3.4) * mix(1.0, smoothstep(1.0, 0.93, ago), 0.0) + smoothstep(0.93, 1.0, ago);
	float c = 0.0;
	c += white * smoothstep(0.62, 1.05, crest + (gust - 0.5) * 0.9) * mix(0.35, 1.0, big) * seen * 0.75;                    // crests that break in the wind
	c += white * 0.16 * smoothstep(0.52, 0.75, gust) ;                                                                      // and what is left of them
	float falls = smoothstep(1.9, 0.75, max(s.x, 0.0) / max(high * big, 0.05)) * smoothstep(0.04, 0.2, big);
	c += froth * falls * mix(0.16, 0.62, fresh);
	float rim = max(s.y, 0.0) / spread;
	float reach = 1.2 + (2.0 + 9.0 * fresh) * big * min(high, 3.0) * 0.5;
	c += froth * smoothstep(reach, reach * 0.2, rim) * mix(0.30, 0.62, fresh) * smoothstep(0.0, 0.10, big + 0.02);
	c += froth * 0.26 * smoothstep(46.0 * big + 4.0, 3.0, rim) * smoothstep(0.02, 0.3, big);
	c = clamp(c, 0.0, 0.90) * mix(0.60, 1.0, smoothstep(0.10, 0.80, d));      // thin water on a beach carries less of it
	if (c > 0.01) {
		vec2 p = at.xz - comes * (high * 0.8 * sin(ago * TAU)) * s.w - vec2(clock * 0.12, clock * 0.05);      // it is carried to and fro
		p += (vec2(textureLod(foam_map, at.zx * 0.045 + clock * 0.004, 0.0).a, textureLod(foam_map, at.xz * 0.045 + 0.5, 0.0).a) - 0.5) * 3.0;
		float lod = log2(max(dot_ * 256.0, 1.0));
		float a = textureLod(foam_map, p * 0.125, max(lod - 3.0, 0.0)).r;
		float b = textureLod(foam_map, p * 0.042, max(lod - 4.6, 0.0)).g;
		float n = mix(b, a, smoothstep(0.15, 0.65, c));
		float close = smoothstep(0.16, 0.03, dot_);                // near the eye one sees that it is bubbles: a finer net in it
		float d2 = 0.5;
		if (close > 0.0) {
			d2 = textureLod(foam_map, p * 0.63 + 0.31, max(lod - 0.7, 0.0)).r;
			n = mix(n, n * 0.62 + d2 * 0.38, close);
		}
		float soft = clamp(dot_ * 0.30, 0.03, 1.2);
		float on = smoothstep(1.0 - c - soft * 0.5, 1.0 - c + soft * 0.5, mix(n, 0.5, smoothstep(0.8, 3.2, dot_) * 0.65));
		on *= mix(1.0, c + 0.15, smoothstep(0.8, 3.2, dot_));
		on = floor(clamp(on, 0.0, 1.0) * 4.0 + 0.5) / 4.0;
		vec3 up_ = normalize(face + vec3(0.0, 0.6, 0.0));
		col = mix(col, foam_tint * (from_sky(up_) + from_sun(up_, free)) * mix(0.72, 1.06, a) * mix(1.0, 0.76 + 0.42 * d2, close) * mix(0.84, 1.0, smoothstep(0.3, 0.9, c)), on * 0.92);
		much = max(much, on);
	}
	float see = 1.0 - exp(-d * (1.0 + 0.7 / max(-look.y, 0.25)) * 0.5 / clear);
	return vec4(through_air(col, at, eye), clamp(max(see, much), 0.0, 1.0));
}
