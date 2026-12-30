// The slow river: green and clear, nearly a mirror. Long smooth streaks go down it with the water; near the banks one sees its pebbles and the weed that bows downstream;
// now and then a ring where a fish came up; rain pricks it. Corner colour: which way it flows (g: x, b: z).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "res://lands/towers/lamps.gdshaderinc"
uniform sampler2D mirror : filter_linear, repeat_disable, hint_default_black;
uniform mat4 into;
uniform float mirrored = 0.0;
uniform vec3 top = vec3(0.3);
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D river : filter_linear, repeat_disable;      // near by: how deep (r), weed (g), free of the bank (b)
uniform vec3 deep = vec3(0.040, 0.085, 0.066);
uniform vec3 shoal = vec3(0.120, 0.160, 0.105);
uniform vec3 bed_tint = vec3(0.8);
uniform float bed = 3.0;
uniform vec3 weed = vec3(0.085, 0.125, 0.045);
uniform float speed = 0.32;                                  // metres a second
uniform float raining = 0.0;
varying vec3 at;
varying vec2 flow;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	flow = COLOR.gb * 2.0 - 1.0;
}

/// one ring now and then in every square of `big` metres
vec2 rings(vec2 p, float big, float every, float luck, float grows_, float some) {
	vec2 cell = floor(p / big);
	float mine = rnd(cell + luck);
	float t = TIME / every + mine * 13.0;
	float n = floor(t);
	float f = fract(t) * every;
	vec2 mid = (cell + 0.5 + (vec2(rnd(cell + n + 3.0), rnd(cell - n + 29.0)) - 0.5) * 0.4) * big;
	vec2 to = p - mid;
	float d = length(to);
	float r = f * grows_;
	float w = big * 0.014;
	float many = 0.0;
	for (int i = 0; i < 2; i++) {
		float x = (d - r + float(i) * w * 2.8) / w;
		many += (i == 0 ? 1.0 : 0.6) * -x * exp(-x * x);
	}
	return to / max(d, 0.01) * many * smoothstep(big * 0.30, 0.0, r) * smoothstep(0.0, big * 0.03, r) * step(some, mine);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec2 here = in_near(at.xz);
	bool by = max(abs(here.x - 0.5), abs(here.y - 0.5)) < 0.495;
	vec4 m = by ? texture(river, here) : vec4(1.0, 0.0, 1.0, 0.0);
	vec2 f = normalize(flow);
	vec2 c = vec2(-f.y, f.x);
	vec2 p = at.xz;
	vec2 q = vec2(dot(p, f) - TIME * speed, dot(p, c));      // along it and across it
	float fine = smoothstep(120.0, 25.0, far);
	vec3 a = texture(grit, vec2(q.x * 0.050, q.y * 0.21)).rgb;
	vec3 b = texture(grit, vec2(q.x * 0.013, q.y * 0.052) + 0.3).rgb;
	float swirl = textureLod(drifting, vec2(q.x * 0.011, q.y * 0.034), 0.0).r;      // smooth and slightly rough tongues beside each other
	float rough = smoothstep(0.50, 0.66, swirl) * m.b;
	vec2 slow = (vec2(b.r, b.g) - vec2(b.g, b.b)) * 1.6;
	vec2 fast = (vec2(a.r, a.g) - vec2(a.g, a.b)) * 1.6;
	vec2 push = slow * 0.012 + fast * (0.005 + 0.030 * rough) * mix(0.35, 1.0, fine);
	if (far < 60.0) {
		push += (rings(p, 11.0, 13.0, 5.0, 0.5, 0.5) + rings(p + 5.0, 17.0, 19.0, 23.0, 0.6, 0.45)) * 0.055 * smoothstep(60.0, 25.0, far) * m.b;
		if (raining > 0.01) {
			push += (rings(p, 0.55, 0.9, 7.0, 0.30, 1.0 - raining) + rings(p + 0.31, 0.46, 0.7, 31.0, 0.30, 1.0 - raining)) * 0.16 * raining * smoothstep(26.0, 8.0, far);
		}
	}
	push += fast * 0.05 * raining;
	vec3 face = normalize(vec3(push.x, 1.0, push.y));
	vec3 back = reflect(look, face);
	back.y = abs(back.y);
	float free = sun_free(at, 0.0);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y));
	vec3 sky_only = shine;
	if (mirrored > 0.0) {
		vec4 u = into * vec4(at, 1.0);
		vec2 uv = vec2(u.x, -u.y) / u.w * 0.5 + 0.5;
		uv += push * vec2(0.9, 2.6) / (0.6 + far * 0.012);
		shine = mix(shine, texture(mirror, clamp(uv, 0.002, 0.998)).rgb, mirrored);
	}
	shine = mix(shine, mix(sky_only, top, 0.4), rough * 0.16);
	float down = clamp(-look.y, 0.0, 1.0);
	float much = mix(0.10, 0.96, pow(1.0 - down, 3.0));
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) + sun_light * (max(sun_to.y, 0.0) * 0.9 + 0.08) * free + from_fire(at, vec3(0.0, 1.0, 0.0)) + from_lamps(at, vec3(0.0, 1.0, 0.0));
	vec3 body = mix(shoal, deep, smoothstep(0.08, 0.75, m.r));
	if (by && m.r < 0.5) {
		vec2 seen = p + push * 2.5 + look.xz / max(-look.y, 0.25) * m.r * 1.2;      // the ground lies deeper than the water's skin
		vec3 ground_ = stuff(bed, seen, far, max(-look.y, 0.12)) * bed_tint;
		if (m.g > 0.02 && far < 90.0) {                        // weed in long tufts, all combed the same way by the water
			vec2 w = vec2(dot(seen, f), dot(seen, c));
			w.y += 0.10 * sin(w.x * 1.1 - TIME * 0.9 + w.y * 0.7);
			float n = textureLod(drifting, vec2(w.x * 0.055, w.y * 0.31), 0.0).r + 0.5 * texture(grit, vec2(w.x * 0.10, w.y * 0.9)).g;
			ground_ = mix(ground_, weed * (0.6 + 1.6 * texture(grit, vec2(w.x * 0.16, w.y * 1.4)).r), smoothstep(0.88 - m.g * 0.34, 0.96 - m.g * 0.34, n));
		}
		body = mix(ground_, body, smoothstep(0.02, 0.46, m.r) * 0.92 + 0.08);
	}
	vec3 col = mix(body * light, shine, much);
	float s = pow(max(dot(back, sun_to), 0.0), 220.0);
	col += sun_light * s * free * (0.6 + 0.7 * rough) * (1.0 - raining);
	ALBEDO = through_air(col, at, eye);
}
