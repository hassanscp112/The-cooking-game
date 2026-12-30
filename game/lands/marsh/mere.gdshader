// The still water of the marsh: almost a perfect mirror. Where a gust touches it, it goes rough and takes the colour of the sky higher up;
// rings where something came up for air; duckweed at the edge of the reeds; close to land one sees its ground.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "res://lands/marsh/wind.gdshaderinc"
uniform sampler2D mirror : filter_linear, repeat_disable, hint_default_black;
uniform mat4 into;
uniform float mirrored = 0.0;
uniform vec3 top = vec3(0.3);
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D mere : filter_linear, repeat_disable;       // near by: how deep (r), how open to the wind (g), duckweed (b), how far in the reeds (a)
uniform vec3 deep = vec3(0.045, 0.060, 0.050);
uniform vec3 shoal = vec3(0.120, 0.115, 0.075);
uniform vec3 bed_tint = vec3(0.8);
uniform float bed = 5.0;
uniform vec3 weed = vec3(0.235, 0.265, 0.105);
uniform float rough = 1.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

/// one ring now and then in every square of `big` metres
vec2 rings(vec2 p, float big, float every, float luck) {
	vec2 cell = floor(p / big);
	float mine = rnd(cell + luck);
	float t = TIME / every + mine * 13.0;
	float n = floor(t);
	float f = fract(t) * every;                               // seconds since it began
	vec2 mid = (cell + 0.5 + (vec2(rnd(cell + n + 3.0), rnd(cell - n + 29.0)) - 0.5) * 0.4) * big;
	vec2 to = p - mid;
	float d = length(to);
	float r = f * 0.55;
	float many = 0.0;
	for (int i = 0; i < 2; i++) {
		float x = (d - r + float(i) * 0.34) / 0.12;
		many += (i == 0 ? 1.0 : 0.6) * -x * exp(-x * x);
	}
	return to / max(d, 0.01) * many * smoothstep(big * 0.30, 0.0, r) * smoothstep(0.0, 0.3, f) * step(0.35, mine);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec2 here = at.xz / NEAR_WIDE + 0.5;
	bool by = max(abs(here.x - 0.5), abs(here.y - 0.5)) < 0.495;
	vec4 m = by ? texture(mere, here) : vec4(1.0, 1.0, 0.0, 0.0);
	float g = gust(at.xz);
	float cat = smoothstep(0.30, 0.55, g) * smoothstep(0.25, 0.8, m.g) * rough;
	vec2 p = at.xz;
	vec3 a = texture(grit, p * 0.16 + wind_way * TIME * -0.020).rgb;
	vec3 b = texture(grit, p * 0.057 - wind_way.yx * TIME * 0.005).rgb;
	vec2 slow = (vec2(b.r, b.g) - vec2(b.g, b.b)) * 1.6;
	vec2 fast = (vec2(a.r, a.g) - vec2(a.g, a.b)) * 1.6;
	vec2 push = slow * 0.010 * (0.35 + 0.65 * m.g) + fast * (0.004 + 0.085 * cat);
	if (far < 45.0) {
		push += (rings(p, 9.0, 11.0, 5.0) + rings(p + 4.0, 13.0, 17.0, 23.0)) * 0.05 * smoothstep(45.0, 20.0, far);
	}
	vec3 face = normalize(vec3(push.x, 1.0, push.y));
	vec3 back = reflect(look, face);
	back.y = abs(back.y);
	float free = sun_free(at, 0.0);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y));
	vec3 sky_only = shine;
	if (mirrored > 0.0) {
		vec4 q = into * vec4(at, 1.0);
		vec2 uv = vec2(q.x, -q.y) / q.w * 0.5 + 0.5;
		uv += push * vec2(0.9, 2.4) / (0.6 + far * 0.012);
		shine = mix(shine, texture(mirror, clamp(uv, 0.002, 0.998)).rgb, mirrored);
	}
	shine = mix(shine, mix(sky_only, top, 0.55), cat * 0.55);   // a rough patch throws back the higher, darker sky
	float down = clamp(-look.y, 0.0, 1.0);
	float much = mix(0.16, 0.97, pow(1.0 - down, 2.6));
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) * mix(1.0, 0.35, m.a) + sun_light * (max(sun_to.y, 0.0) * 0.9 + 0.08) * free + from_fire(at, vec3(0.0, 1.0, 0.0));
	vec3 body = mix(shoal, deep, smoothstep(0.03, 0.40, m.r));
	if (by && m.r < 0.12) {
		vec3 ground_ = stuff(bed, p + push * 2.0, far, max(-look.y, 0.12)) * bed_tint;
		body = mix(ground_, body, smoothstep(0.0, 0.11, m.r) * 0.9 + 0.1);
	}
	vec3 col = mix(body * light, shine, much);
	if (m.b > 0.02 && far < 160.0) {                           // duckweed: thousands of small leaves, closed near the reeds, torn to pieces outside
		float size = exp2(-floor(max(log2(far / 7.0), 0.0)));
		vec2 q = floor((p + push * 0.6) * 34.0 * size) / (34.0 * size);
		float n = textureLod(grit, q * 0.085, 0.0).g * 1.15 + textureLod(drifting, q * 0.11, 0.0).r * 0.55 + (rnd(q * 34.0 * size) - 0.5) * 0.34;
		float on = step(1.02 - m.b * 0.66, n);
		vec3 leaf = weed * (0.72 + 0.62 * rnd(q * 34.0 * size + 9.0));
		col = mix(col, leaf * light, on * 0.92);
	}
	float s = pow(max(dot(back, sun_to), 0.0), 260.0);
	col += sun_light * s * free * (0.5 + 0.9 * cat);
	ALBEDO = through_air(col, at, eye);
}
