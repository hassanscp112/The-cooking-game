// The sheet of water inside the reef (outside of it lies the shared sea, lands/sea, whose swell arrives here): what the sky throws on it, small waves that come in to the sand, the swell that breaks on the reef, foam. What lies under it is painted by
// the ground, the corals and the roots themselves (in_water in coast.gdshaderinc), so this sheet is clear and only adds what is on top.
// UV: metres inside the reef (x).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, blend_mix, depth_draw_never;

#include "res://lands/light.gdshaderinc"
#include "coast.gdshaderinc"
#include "res://lands/sea/sea.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D faces : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D mirror : filter_linear, repeat_disable, hint_default_black;
uniform mat4 into;
uniform float mirrored = 0.0;                                // lands/glass.gd says so
uniform float mirrors = 0.0;                                 // whether the creek's mirror is on at all (lands/beach/beach.gd)
uniform vec3 top = vec3(0.3);
uniform float waves = 0.030;
uniform float breaks = 1.35;                                 // how high the swell stands up on the reef
uniform float most = 0.34;                                   // no more of the sky than this in the lagoon, or it is not turquoise any more
uniform vec3 foam_tint = vec3(0.86, 0.87, 0.84);
uniform vec4 boats[3];                                       // what floats on it: x, z, which way it lies, half its length
uniform float shines = 0.0;                                  // at night a breaking wave glimmers (small living things in warm sea do that)
varying vec3 at;
varying float inside;                                        // metres inside the reef
varying float lift;

/// the swell from outside on its way over the reef: how long ago its crest was here (0 to 1), and how high it stands
vec2 rolls(vec2 xz, float h) {
	vec4 s = shore_at(xz);
	s.z += (textureLod(drifting, xz * 0.0046, 0.0).r - 0.5) * 22.0;                          // it does not fall over everywhere at once
	float a = breaks * sets(dot(xz, comes) + s.z) * mix(0.45, 1.0, smoothstep(-2.4, -1.0, h));
	return vec2(since_crest(xz, s), a * mix(1.0, 0.16, smoothstep(-4.0, 16.0, inside)) * smoothstep(46.0, 14.0, inside));
}

float bump(float f) {                                        // steep in front, long behind
	return f > 0.86 ? smoothstep(0.86, 1.0, f) : pow(1.0 - f / 0.86, 3.0);
}

float luck(vec2 p) {                                         // like rnd, for very small cells far from the middle, where rnd falls into rows
	vec3 q = fract(mod(p, 1021.0).xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	inside = UV.x;
	lift = 0.0;
	if (inside < 48.0) {
		float h = coast_at(at.xz).r;
		vec2 r = rolls(at.xz, h);
		vec4 s = shore_at(at.xz);
		lift = mix(swell_at(at.xz, s, vec2(0.0), 2.0).x, bump(r.x) * r.y, smoothstep(-15.0, -7.0, inside)) * step(h, -0.02);
		at.y += lift;
	}
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < 0.0) {                       // the mirror's eye
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec4 c0 = coast_raw(at.xz);
	float rock = -c0.b;                                         // over 0: a stone stands close by
	c0.b = max(c0.b, 0.0);
	float h = c0.r;
	float still = c0.b;
	float deep = -h;
	vec3 a = texture(grit, at.xz * 0.13 + vec2(TIME * 0.011, TIME * 0.004)).rgb;
	vec3 b = texture(grit, at.xz * 0.047 - vec2(TIME * 0.005, -TIME * 0.003)).rgb;
	vec2 push = (vec2(a.r, b.g) - vec2(a.g, b.r)) + (vec2(a.b, b.b) - 0.25) * 0.6;
	float rough = mix(1.0, 0.10, still) * smoothstep(0.0, 0.25, deep);
	vec3 face = vec3(push.x * waves * 8.0 * rough, 1.0, push.y * waves * 8.0 * rough);
	// the small waves of the lagoon, on their way to the sand
	float g = wave_at(at.xz) - c0.g / apart;
	float f = fract(g);
	float n = floor(g);
	float D = max(-c0.g, 0.0);
	float strong = rnd(vec2(n, 3.0)) * 0.6 + 0.4;
	float live = (1.0 - still) * smoothstep(0.02, 0.10, deep);
	float up = smoothstep(46.0, 6.0, D) * strong * live * smoothstep(0.35, 0.60, textureLod(drifting, at.xz * 0.018 + n * 0.29, 0.0).r + 0.25);
	float grain = textureLod(drifting, at.xz * 0.27 + n * 0.17, 0.0).r;
	float fine = textureLod(drifting, at.xz * 0.80 + vec2(TIME * 0.02, n * 0.41), 0.0).r;
	float front = smoothstep(0.88, 0.99, f);
	float broad = 0.05 + 0.26 * smoothstep(9.0, 1.0, D);
	float dense = max(step(f, broad * (0.45 + grain)) * smoothstep(10.0 + 9.0 * grain, 5.0, D) * mix(0.44, 0.62, smoothstep(0.8, 3.0, D)), behind(f) * smoothstep(9.0, 0.5, D));
	float foam = foam_on(at.xz - vec2(0.0, n * 3.7), dense * smoothstep(0.06, 0.42, up), far);
	// the reef
	float white = 0.0;
	if (inside < 48.0) {
		vec2 r = rolls(at.xz, c0.r);
		float tops = smoothstep(-16.0, -2.0, inside) * smoothstep(-2.6, -1.0, c0.r);
		float trail = mix(0.10, 0.62, smoothstep(-8.0, 6.0, inside)) * smoothstep(48.0, 12.0, inside);
		float thick = 0.60 * step(r.x, trail * (0.25 + 0.5 * grain)) * step(0.10, r.y);                  // where it falls over just now
		thick = max(thick, (0.38 - 0.36 * r.x) * smoothstep(34.0, 4.0, inside));                           // and what is left of it
		white = foam_on(at.xz * 0.8 + vec2(r.x * 3.0, 0.0), thick * tops, far);
		face.x -= (smoothstep(0.80, 1.0, r.x) - smoothstep(0.30, 0.0, r.x) * 0.7) * r.y * 0.35;
	}
	foam = max(foam, white);
	face = normalize(face);
	vec3 back = reflect(look, face);
	back.y = abs(back.y);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y));
	float free = sun_free(at, max(deep, 0.0) + 0.1);
	vec2 here = in_near(at.xz);
	float open = max(abs(here.x - 0.5), abs(here.y - 0.5)) < 0.495 ? texture(faces, here).b : 1.0;
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) * mix(mix(0.35, 0.60, still), 1.0, open) + from_sun(vec3(0.0, 1.0, 0.0), free);
	if (rock > 0.004) {                                        // the old coral stands on its head in the water
		float wide = max(length(back.xz), 0.05);
		vec2 d = back.xz / wide;
		float climb = back.y / wide;
		for (float s = 1.0; s < 16.0; s *= 1.7) {
			float over = climb * s;
			if ((-coast_raw(at.xz + d * s).b - 0.02) * 10.0 > max(over, 0.4)) {
				shine = mix(vec3(0.035, 0.032, 0.026), vec3(0.200, 0.180, 0.145), smoothstep(0.8, 2.6, over)) * from_sky(vec3(-d.x, 0.2, -d.y)) * 1.3;
				break;
			}
		}
	}
	if (mirrored * mirrors * still > 0.0) {
		vec4 m = into * vec4(at.x, 0.0, at.z, 1.0);
		vec2 uv = vec2(m.x, -m.y) / m.w * 0.5 + 0.5;
		uv += push * 0.012 * vec2(1.0, 2.2) / (1.0 + far * 0.02);
		shine = mix(shine, texture(mirror, clamp(uv, 0.002, 0.998)).rgb, mirrors * still);
	}
	for (int i = 0; i < 3; i++) {                              // close to a hull the water shows the hull and not the sky
		vec2 d = at.xz - boats[i].xy;
		if (dot(d, d) < 40.0) {
			float c = cos(boats[i].z);
			float s = sin(boats[i].z);
			vec2 e = d + back.xz / max(back.y, 0.15) * 0.28;
			d = vec2(c * d.x - s * d.y, s * d.x + c * d.y) / vec2(boats[i].w * 0.98, 0.60);
			e = vec2(c * e.x - s * e.y, s * e.x + c * e.y) / vec2(boats[i].w * 1.02, 0.66);
			shine = mix(shine, vec3(0.085, 0.065, 0.048) * sky_up, max(smoothstep(1.10, 0.92, length(d)), smoothstep(1.12, 0.96, length(e))));
		}
	}
	float graze = pow(1.0 - clamp(-dot(look, face), 0.0, 1.0), 5.0);
	float rimmed = smoothstep(4.0, -12.0, inside);              // here this sheet turns into the shared sea, and has to look like it at its rim
	graze = mix(graze, pow(1.0 - clamp(-dot(look, face) + 0.11, 0.0, 1.0), 5.0), rimmed);
	float open_sea = max(smoothstep(4.0, 14.0, deep), rimmed);
	float much = (0.025 + 0.975 * graze);
	much = min(much, mix(mix(most, 0.85, open_sea), 0.92, still));
	// a wave's front is a little darker and greener, its back catches the sky
	vec3 col = shine;
	float alpha = much * smoothstep(0.0, 0.05, deep);
	vec3 body = gives / drinks * light;
	float edge = front * up * 0.42 * smoothstep(0.06, 0.40, deep);
	col = mix(col, body * 0.9, edge / max(alpha + edge, 0.001));
	alpha = min(alpha + edge, 1.0);
	float lit = step(f, 0.10) * up * (1.0 - smoothstep(60.0, 160.0, far));
	col = mix(col, light * vec3(0.62, 0.72, 0.70), lit * 0.35);
	alpha = max(alpha, lit * 0.28);
	// the sun on it: single dots, a road of them when it stands low
	float low = smoothstep(0.45, 0.05, sun_to.y);
	vec3 half_ = normalize(sun_to - look);
	vec2 cell = floor(at.xz * exp2(floor(log2(460.0 / far))));                  // never bigger than one dot: two or three beside each other could look like a cross
	vec3 lean = normalize(face + vec3(luck(cell + floor(TIME * 3.0) * 7.0) - 0.5, 0.0, luck(cell + 337.0 + floor(TIME * 3.0) * 7.0) - 0.5) * mix(0.16, 0.05, still) * (1.0 + low));
	float hit = step(0.980, dot(lean, half_)) * step(0.982, luck(cell + 55.0 + floor(TIME * 4.0) * 13.0));
	float glow = pow(max(dot(back, sun_to), 0.0), mix(90.0, 40.0, low)) * (0.30 + 0.45 * low);
	float shone = clamp(hit * 0.75 + glow, 0.0, 1.0) * free * smoothstep(0.0, 0.05, sun_to.y) * smoothstep(0.20, 0.68, max(sun_light.r, sun_light.b * 1.25)) * mix(1.0, 0.35, still);      // it goes out with the sun, or a dark blot stays behind
	col = mix(col, sun_light * mix(vec3(1.1, 1.05, 1.0), vec3(1.40, 1.02, 0.86), low), shone / max(max(alpha, shone), 0.001));
	alpha = max(alpha, shone);
	for (int i = 0; i < 3; i++) {                              // where a hull parts the water: a dark rim, and light on the little waves round it
		vec2 d = at.xz - boats[i].xy;
		if (dot(d, d) < 30.0) {
			float c = cos(boats[i].z);
			float s = sin(boats[i].z);
			d = vec2(c * d.x - s * d.y, s * d.x + c * d.y) / vec2(boats[i].w, 0.62);
			float o = length(d) + (fine - 0.5) * 0.35;
			float ring = smoothstep(1.28, 1.16, o) * smoothstep(0.98, 1.06, o);
			col = mix(col, light * vec3(0.66, 0.74, 0.72), ring * 0.8);
			alpha = max(alpha, ring * 0.55);
		}
	}
	if (rimmed > 0.0) {                                           // the numbers are those of the paint "sea" (lands/looks/beach.gd)
		float d = max(deep + lift, 0.0);
		float see = (1.0 - exp(-d * (1.0 + 0.7 / max(-look.y, 0.25)) * 0.5 / 4.5)) * rimmed * (1.0 - alpha);
		col = (col * alpha + mix(vec3(0.080, 0.300, 0.300), vec3(0.016, 0.100, 0.150), smoothstep(1.5, 14.0, d)) * light * see) / max(alpha + see, 0.001);
		alpha += see;
	}
	foam *= step(0.0, deep);                                      // from here on the sand carries it (two nets over each other would be one white patch)
	vec3 pale = foam_tint * light * 0.95 + vec3(0.012, 0.085, 0.130) * shines;
	col = mix(col, pale, foam * 0.92);
	alpha = max(alpha, foam * 0.92);
	vec3 seen = through_air(col, at, eye);
	ALBEDO = seen;
	ALPHA = alpha;
}
