// A hot spring: clear water that turns milky blue with depth, because the finest dust of white stone hangs in it and scatters the light. One material for all pools.
// Corner colour: which water (r: 0 blue, 1 green, 2 milky, 3 rust, 4 clear; of 8), how much it moves (g), luck (b). How deep it is, is asked from the table of heights.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "sky_in_water.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D bed : filter_linear, repeat_disable;        // the ground under it in metres
uniform vec2 bed_mid = vec2(0.0);
uniform float bed_wide = 512.0;
uniform float floor_ = 5.0;                                   // what lies on its ground
uniform vec3 floor_tint = vec3(1.0);
const vec3 DEEP[5] = {vec3(0.055, 0.30, 0.40), vec3(0.10, 0.36, 0.27), vec3(0.42, 0.60, 0.62), vec3(0.34, 0.17, 0.08), vec3(0.20, 0.42, 0.42)};
const vec3 MILK[5] = {vec3(0.30, 0.60, 0.64), vec3(0.34, 0.60, 0.46), vec3(0.56, 0.70, 0.71), vec3(0.50, 0.30, 0.15), vec3(0.36, 0.56, 0.55)};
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
	int kind = int(mine.r * 8.0 + 0.5);
	vec2 q = at.xz;
	float depth = max(at.y - textureLod(bed, (at.xz - bed_mid) / bed_wide + 0.5, 0.0).r, 0.0);
	// hot water rises in the middle and runs to the rim: slow soft swells, and small shivers where gas comes up
	vec2 a = vec2(textureLod(drifting, q * 0.055 + TIME * vec2(0.006, 0.004), 0.0).r, textureLod(drifting, q.yx * 0.055 - TIME * vec2(0.005, 0.007) + 0.4, 0.0).r) - 0.5;
	vec2 b = vec2(textureLod(drifting, q * 0.31 + TIME * vec2(0.034, 0.021), 0.0).r, textureLod(drifting, q.yx * 0.31 - TIME * vec2(0.028, 0.038) + 0.7, 0.0).r) - 0.5;
	float stir = smoothstep(0.9, 3.0, depth) * mine.g;
	vec2 push = a * 0.030 + b * (0.030 + 0.16 * stir) * smoothstep(90.0, 12.0, far);
	vec3 face = normalize(vec3(push.x, 1.0, push.y));
	vec3 back = reflect(look, face);
	back.y = max(abs(back.y), 0.004);
	back = normalize(back);
	vec3 shine = sky_look(back);
	vec4 bank = near_look(at + vec3(0.0, 0.03, 0.0), back);
	shine = mix(shine, bank.rgb, bank.a);
	float free = sun_free(at, 0.1);
	float steep = clamp(dot(-look, face), 0.0, 1.0);
	float much = mix(0.03, 0.88, pow(1.0 - steep, 4.0));
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) + from_sun(vec3(0.0, 1.0, 0.0), free) + from_fire(at, vec3(0.0, 1.0, 0.0));
	float through = depth / max(sqrt(1.0 - (1.0 - steep * steep) / 1.77), 0.3);      // how much water the look goes through
	vec2 under_ = at.xz + look.xz / max(-look.y, 0.35) * min(depth, 0.6) * 0.75 + push * depth;
	vec3 stone = stuff(floor_, under_, far, max(steep, 0.15)) * floor_tint;
	float net = textureLod(drifting, under_ * 0.42 + a * 0.6, 0.0).r + textureLod(drifting, under_ * 0.57 - b * 0.35 + 0.3, 0.0).r;      // the sun's net on the shallow ground
	stone *= 1.0 + 0.20 * free * smoothstep(0.10, 0.02, abs(net - 1.0)) * smoothstep(1.4, 0.15, depth);
	vec3 clear = exp(-through * (kind == 3 ? vec3(0.5, 1.3, 2.2) : vec3(1.55, 0.26, 0.20)));      // red goes first
	float hangs = 1.0 - exp(-through * (kind == 2 ? 1.5 : (kind == 4 ? 0.35 : 0.62)));
	vec3 body = mix(MILK[kind], DEEP[kind], smoothstep(0.5, 4.2, depth)) * (0.92 + 0.22 * a.x);
	vec3 col = mix(stone * clear, body, hangs) * light;
	col = mix(col, shine, much);
	vec2 dash = floor(q * vec2(9.0, 9.0) + b * 3.0);            // the sun breaks into single glints and never stands in it as a round white thing
	float glint = pow(max(dot(back, sun_to), 0.0), 60.0);
	col += sun_light * free * 0.50 * step(0.80 - 0.35 * glint, rnd(dash + floor(TIME * 3.0) * 7.0)) * step(0.25, glint);
	// strings of small bubbles over the hole, and pale crusts that swim to the rim
	if (stir > 0.05 && far < 45.0) {
		vec2 cell = floor(q * 5.0);
		float beat = fract(TIME * (0.35 + 0.5 * rnd(cell)) + rnd(cell + 13.0));
		vec2 o = fract(q * 5.0) - 0.3 - 0.4 * vec2(rnd(cell + 5.0), rnd(cell + 29.0));
		float r = length(o) * 5.0;
		float up = step(0.80, rnd(cell + 3.0)) * stir;
		col = mix(col, light * vec3(0.78, 0.90, 0.92), up * step(r, 1.0) * step(beat, 0.55) * 0.55);
	}
	float crust = textureLod(grit, q * 0.8 + a * 0.4, clamp(log2(far * 0.10), 0.0, 5.0)).g + textureLod(drifting, q * 0.23 + TIME * 0.003, 0.0).r * 0.5;
	col = mix(col, light * vec3(0.74, 0.76, 0.72), step(0.70, crust) * smoothstep(0.10, 0.02, depth) * 0.6);
	col = mix(col, vec3(0.42) * light, plain);
	ALBEDO = through_air(col, at, eye);
}
