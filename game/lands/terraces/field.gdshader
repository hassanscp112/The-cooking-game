// The water of a rice field: a finger of clear water over mud that shows the whole sky as soon as one looks along it. What grows in it is painted here from far away and
// stands in it as real plants near by. Corner colour: what grows (r: 0 nothing, 1 young rice, 2 red water fern, 3 thick rice), luck (g), which way its rows run (b).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "sky_in_water.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D edges : filter_linear, repeat_disable;      // how far it is to the next bank (r: 0 to 1 is 0 to 6 m), over the near ground
uniform float mud = 3.0;
uniform vec3 mud_tint = vec3(1.0);
uniform float rice = 11.0;
uniform vec3 young = vec3(0.21, 0.27, 0.115);
uniform vec3 thick = vec3(0.21, 0.28, 0.12);
uniform vec3 ripe = vec3(0.36, 0.31, 0.15);
uniform vec3 fern = vec3(0.22, 0.115, 0.085);
uniform float waves = 0.0026;
uniform float planted_until = 40.0;                          // so far real plants stand in it
uniform float plain = 0.0;
varying vec3 at;
varying flat vec4 mine;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	mine = COLOR;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float what = floor(mine.r * 4.0);
	float luck = mine.g;
	vec2 here = at.xz / NEAR_WIDE + 0.5;
	float bank = textureLod(edges, here, 0.0).r * 6.0;
	// a breath of wind goes over the fields now and then and takes the picture away
	float gust = smoothstep(0.52, 0.72, textureLod(drifting, at.xz * 0.0085 - vec2(0.9, 0.45) * TIME * 0.012, 0.0).r);
	vec2 q = at.xz;
	vec3 a = texture(grit, q * 0.23 + TIME * vec2(0.011, 0.006)).rgb;
	vec3 b = texture(grit, q * 0.09 - TIME * vec2(0.007, 0.004)).rgb;
	vec2 push = (vec2(a.r, b.g) - vec2(a.g, b.r)) + (vec2(a.b, b.b) - 0.25) * 0.5;
	float w = waves * (1.0 + 9.0 * gust);
	vec3 face = normalize(vec3(push.x * w * 8.0, 1.0, push.y * w * 8.0));
	vec3 back = reflect(look, face);
	back.y = max(abs(back.y), 0.004);
	back = normalize(back);
	vec3 shine = sky_look(back);
	vec4 before = near_look(at + vec3(0.0, 0.03, 0.0), back);
	shine = mix(shine, before.rgb, before.a);
	float free = sun_free(at, 0.2);
	float steep = clamp(-look.y, 0.0, 1.0);
	float much = mix(0.15, 0.97, pow(1.0 - steep, 2.2));
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) + from_sun(vec3(0.0, 1.0, 0.0), free) + from_fire(at, vec3(0.0, 1.0, 0.0));
	// the mud under it, seen a little deeper than the water stands
	vec2 bed = at.xz + look.xz / max(steep, 0.25) * 0.10;
	vec3 ground_ = stuff(mud, bed, far, max(steep, 0.1)) * mud_tint;
	float murk = 0.55 + 0.25 * textureLod(drifting, at.xz * 0.05 + luck, 0.0).r;
	vec3 body = ground_ * mix(1.0, murk, smoothstep(0.0, 1.2, bank)) * mix(vec3(1.0), vec3(0.82, 0.98, 0.86), smoothstep(0.1, 1.0, bank));
	vec3 col = mix(body * light, shine, much);
	// what grows
	float r = mine.b * 3.14159265;
	vec2 rows = vec2(dot(at.xz, vec2(cos(r), sin(r))), dot(at.xz, vec2(-sin(r), cos(r))));
	float blot = textureLod(drifting, at.xz * 0.031 + luck * 3.0, 0.0).r * 0.6 + textureLod(drifting, at.xz * 0.13 + luck, 0.0).r * 0.4;
	float fine = textureLod(grit, at.xz * 0.9, clamp(log2(far * 0.10), 0.0, 5.0)).g;
	if (what > 0.5 && what < 1.5) {
		vec2 cell = floor(rows / vec2(0.42, 0.34));
		vec2 c = fract(rows / vec2(0.42, 0.34)) - 0.5 + (vec2(rnd(cell), rnd(cell + 31.0)) - 0.5) * 0.5;
		float tuft = smoothstep(0.26, 0.12, length(c)) * step(0.3, rnd(cell + 57.0));
		float share = clamp(0.12 / max(steep, 0.10), 0.12, 0.88) * mix(0.35, 1.0, smoothstep(planted_until * 0.45, planted_until, far));
		float on = mix(tuft * step(0.25, share), share, smoothstep(9.0, 26.0, far));
		on *= smoothstep(-0.1, 0.5, bank) * smoothstep(0.18, 0.40, blot + 0.10);
		vec3 leaf = mix(young, young * vec3(1.25, 1.10, 0.70), luck) * (0.70 + 0.9 * fine);
		col = mix(col, leaf * light, clamp(on, 0.0, 0.92));
	} else if (what > 1.5 && what < 2.5) {
		float lies = blot * 0.75 + fine * 0.45 + 0.20 * smoothstep(1.6, 0.0, bank);
		float on = step(mix(0.47, 0.60, luck), lies);
		vec3 leaf = mix(fern, vec3(0.22, 0.24, 0.09), step(0.66, textureLod(drifting, at.xz * 0.09 + 0.3, 0.0).r + (luck - 0.5) * 0.35)) * (0.55 + 1.5 * fine);
		col = mix(col, leaf * light, on * 0.94);
	} else if (what > 2.5) {
		vec3 top_ = stuff(rice, rows, far, max(steep, 0.2));
		vec3 leaf = mix(thick, ripe, step(0.80, luck)) * (0.35 + 2.0 * top_.g) * (0.8 + 0.5 * blot);
		float on = smoothstep(-0.15, 0.15, bank + 0.25 * (fine - 0.3));
		col = mix(col, leaf * light, on);
	}
	col = mix(col, vec3(0.42) * light, plain);
	ALBEDO = through_air(col, at, eye);
}
