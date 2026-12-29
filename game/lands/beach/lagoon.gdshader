// The sheet of water itself: what the sky throws on it, small waves that come in to the sand, the swell that breaks on the reef, foam. What lies under it is painted by
// the ground, the corals and the roots themselves (in_water in coast.gdshaderinc), so this sheet is clear and only adds what is on top.
// UV: metres inside the reef (x), 1: it carries its own colour, out where the land's tables end (y).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, blend_mix, depth_draw_never;

#include "res://lands/light.gdshaderinc"
#include "coast.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D faces : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D mirror : filter_linear, repeat_disable, hint_default_black;
uniform mat4 into;
uniform float mirrored = 0.0;                                // lands/glass.gd says so
uniform float mirrors = 0.0;                                 // whether the creek's mirror is on at all (lands/beach/beach.gd)
uniform vec3 top = vec3(0.3);
uniform float waves = 0.030;
uniform float swell = 0.55;                                  // height of the waves out at sea
uniform float breaks = 1.25;                                 // and where they stand up on the reef
uniform float most = 0.46;                                   // no more of the sky than this in the lagoon, or it is not turquoise any more
uniform vec3 foam_tint = vec3(0.86, 0.87, 0.84);
uniform float shines = 0.0;                                  // at night a breaking wave glimmers (small living things in warm sea do that)
varying vec3 at;
varying vec2 how;
varying float high;

/// waves from outside: which part of the wave this is (0 its crest, just after: its back), and how high they stand here
vec2 rolls(vec2 xz, float inside, float h) {
	float ph = TIME / 9.0 + textureLod(drifting, xz * 0.0021, 0.0).r * 1.6 - inside / 44.0;
	float a = mix(swell, breaks, smoothstep(-60.0, -8.0, inside)) * smoothstep(-900.0, -200.0, inside) * smoothstep(0.55, 1.05, 0.55 + textureLod(drifting, xz * 0.012 + floor(ph) * 0.31, 0.0).r);
	a *= mix(1.0, 0.16, smoothstep(-4.0, 16.0, inside)) * smoothstep(46.0, 14.0, inside);
	return vec2(fract(ph), a * mix(0.45, 1.0, smoothstep(-2.4, -1.0, h) + step(inside, -30.0)));
}

float bump(float f) {                                        // steep in front, long behind
	return f > 0.86 ? smoothstep(0.86, 1.0, f) : pow(1.0 - f / 0.86, 3.0);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	how = UV;
	high = 0.0;
	if (how.x < 48.0 && how.x > -99.0) {
		vec4 c = coast_at(at.xz);
		vec2 r = rolls(at.xz, how.x, c.r);
		high = bump(r.x) * r.y;
		at.y += high * step(c.r, -0.02);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0) {                       // the mirror's eye
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec4 c0 = coast_at(at.xz);
	float h = mix(c0.r, -40.0, how.y);
	float still = c0.b * (1.0 - how.y);
	float deep = -h;
	vec3 a = texture(grit, at.xz * 0.13 + vec2(TIME * 0.011, TIME * 0.004)).rgb;
	vec3 b = texture(grit, at.xz * 0.047 - vec2(TIME * 0.005, -TIME * 0.003)).rgb;
	vec2 push = (vec2(a.r, b.g) - vec2(a.g, b.r)) + (vec2(a.b, b.b) - 0.25) * 0.6;
	float rough = mix(1.0, 0.10, still) * smoothstep(0.0, 0.25, deep);
	vec3 face = vec3(push.x * waves * 8.0 * rough, 1.0, push.y * waves * 8.0 * rough);
	// the small waves of the lagoon, on their way to the sand
	float g = wave_at(at.xz) - c0.g / long_;
	float f = fract(g);
	float n = floor(g);
	float D = max(-c0.g, 0.0);
	float strong = rnd(vec2(n, 3.0)) * 0.6 + 0.4;
	float live = (1.0 - still) * (1.0 - how.y) * smoothstep(0.02, 0.10, deep);
	float up = smoothstep(46.0, 6.0, D) * strong * live * smoothstep(0.35, 0.60, textureLod(drifting, at.xz * 0.018 + n * 0.29, 0.0).r + 0.25);
	float grain = textureLod(drifting, at.xz * 0.27 + n * 0.17, 0.0).r;
	float fine = textureLod(drifting, at.xz * 0.80 + vec2(TIME * 0.02, n * 0.41), 0.0).r;
	float front = smoothstep(0.88, 0.99, f);
	float broad = 0.05 + 0.26 * smoothstep(9.0, 1.0, D);
	float foam = step(f, broad * (0.45 + grain)) * smoothstep(10.0 + 9.0 * grain, 5.0, D) * step(0.25, up);
	foam = max(foam, step(0.72 - 0.30 * smoothstep(8.0, 0.0, D) + 0.55 * f, grain * 0.5 + fine * 0.62) * smoothstep(9.0, 3.0, D) * step(0.2, up) * 0.75);
	// the reef
	float white = 0.0;
	if (how.x < 48.0 && how.x > -99.0) {
		vec2 r = rolls(at.xz, how.x, c0.r);
		float tops = smoothstep(-16.0, -2.0, how.x) * smoothstep(-2.6, -1.0, c0.r);
		float trail = mix(0.10, 0.62, smoothstep(-8.0, 6.0, how.x)) * smoothstep(48.0, 12.0, how.x);
		white = step(r.x, trail * (0.5 + 0.8 * grain)) * tops * step(0.10, r.y);
		white = max(white, step(0.66 + 0.35 * r.x, grain * 0.55 + fine * 0.55) * tops * smoothstep(40.0, 6.0, how.x));
		face.x -= (smoothstep(0.80, 1.0, r.x) - smoothstep(0.30, 0.0, r.x) * 0.7) * r.y * 0.35;
	}
	foam = max(foam, white);
	face = normalize(face);
	vec3 back = reflect(look, face);
	back.y = abs(back.y);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y));
	if (mirrored * mirrors * still > 0.0) {
		vec4 m = into * vec4(at.x, 0.0, at.z, 1.0);
		vec2 uv = vec2(m.x, -m.y) / m.w * 0.5 + 0.5;
		uv += push * 0.012 * vec2(1.0, 2.2) / (1.0 + far * 0.02);
		shine = mix(shine, texture(mirror, clamp(uv, 0.002, 0.998)).rgb, mirrors * still);
	}
	float free = sun_free(at, max(deep, 0.0) + 0.1);
	float graze = pow(1.0 - clamp(-dot(look, face), 0.0, 1.0), 5.0);
	float open_sea = smoothstep(4.0, 14.0, deep);
	float much = (0.025 + 0.975 * graze);
	much = min(much, mix(mix(most, 0.72, open_sea), 0.92, still));
	vec2 here = in_near(at.xz);
	float open = max(abs(here.x - 0.5), abs(here.y - 0.5)) < 0.495 ? texture(faces, here).b : 1.0;
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) * mix(0.35, 1.0, open) + from_sun(vec3(0.0, 1.0, 0.0), free);
	// a wave's front is a little darker and greener, its back catches the sky
	vec3 col = shine;
	float alpha = much * smoothstep(0.0, 0.05, deep);
	vec3 body = gives / drinks * light;
	float edge = front * up * 0.42;
	col = mix(col, body * 0.9, edge / max(alpha + edge, 0.001));
	alpha = min(alpha + edge, 1.0);
	float lit = step(f, 0.10) * up * (1.0 - smoothstep(60.0, 160.0, far));
	col = mix(col, light * vec3(0.62, 0.72, 0.70), lit * 0.35);
	alpha = max(alpha, lit * 0.28);
	// the sun on it: single dots, a road of them when it stands low
	float low = smoothstep(0.45, 0.05, sun_to.y);
	vec3 half_ = normalize(sun_to - look);
	vec2 cell = floor(at.xz * exp2(floor(log2(150.0 / far))) * vec2(1.0, 1.0));
	vec3 lean = normalize(face + vec3(rnd(cell + floor(TIME * 3.0)) - 0.5, 0.0, rnd(cell + 37.0 + floor(TIME * 3.0)) - 0.5) * mix(0.16, 0.05, still) * (1.0 + low));
	float hit = step(0.982, dot(lean, half_)) * step(0.45, rnd(cell + 5.0));
	float glow = pow(max(dot(back, sun_to), 0.0), mix(90.0, 26.0, low)) * (0.30 + 0.25 * low);
	float shone = clamp(hit * 0.75 + glow, 0.0, 1.0) * free * step(0.001, sun_to.y) * mix(1.0, 0.35, still);
	col = mix(col, sun_light * 1.15, shone / max(max(alpha, shone), 0.001));
	alpha = max(alpha, shone);
	if (how.y > 0.0) {                                         // out there it carries its own colour
		col = mix(body, col, alpha);
		alpha = 1.0;
	}
	foam *= step(0.5, foam + (rnd(floor(at.xz * 24.0)) - 0.5) * 0.3) * smoothstep(0.0, 0.03, deep + high);
	vec3 pale = foam_tint * light * 0.95 + vec3(0.03, 0.16, 0.24) * shines;
	col = mix(col, pale, foam * 0.92);
	alpha = max(alpha, foam * 0.92);
	vec3 seen = through_air(col, at, eye);
	ALBEDO = seen;
	ALPHA = alpha;
}
