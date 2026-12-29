// Quick cold water out of the ice: milky green, with foam where it hurries. UV runs with it: metres across, metres along.
// Corner colour: how deep (r), how much foam (g), which way it runs (b: x, a: z).
// What stands behind it is worked out, not drawn a second time: the look goes back up and meets the woods, the wall or the sky.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec3 top = vec3(0.3);
uniform vec3 deep = vec3(0.13, 0.22, 0.21);
uniform vec3 shoal = vec3(0.24, 0.33, 0.29);
uniform vec3 white = vec3(0.80, 0.86, 0.86);
uniform vec3 woods = vec3(0.10, 0.14, 0.09);
uniform vec3 stone = vec3(0.30, 0.32, 0.32);
uniform float bed = 12.0;
uniform float quick = 2.2;                                    // metres a second
uniform float rough = 0.20;
uniform float walls_at = 215.0;                               // how far from the middle the valley's walls stand
varying vec3 at;
varying flat vec2 run;
varying vec4 c0;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	c0 = COLOR;
	run = normalize(COLOR.ba * 2.0 - 1.0 + vec2(0.0001));
}

float high(vec2 q) {                                          // the skin of the water, about -1 to 1
	return (textureLod(drifting, q * vec2(0.060, 0.026), 0.0).r + 0.55 * textureLod(drifting, q.yx * vec2(0.071, 0.170) + 0.3, 0.0).r + 0.30 * textureLod(drifting, q * vec2(0.41, 0.19), 0.0).r) * 1.08 - 1.0;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec2 q = vec2(UV.x, UV.y - TIME * quick);
	vec2 slow = vec2(UV.x, UV.y - TIME * quick * 0.55 + 31.0);
	float hurry = c0.g;
	float h = high(q);
	float e = 0.35;
	vec2 slope = vec2(high(q + vec2(e, 0.0)) - h, high(q + vec2(0.0, e)) - h) / e + 0.6 * (vec2(high(slow * 0.6 + vec2(e, 0.0)), high(slow * 0.6 + vec2(0.0, e))) - high(slow * 0.6)) / e;
	slope *= rough * (0.45 + 1.3 * hurry) * smoothstep(260.0, 30.0, far);
	vec2 side = vec2(-run.y, run.x);
	vec2 s = side * slope.x + run * slope.y;
	vec3 face = normalize(vec3(-s.x, 1.0, -s.y));
	vec3 back = reflect(look, face);
	back.y = abs(back.y) + 0.02;
	// sky, wall or wood?
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y));
	float t = (sign(back.x) * walls_at - at.x) / (back.x + sign(back.x) * 0.001);
	float meets = back.y * t + textureLod(drifting, vec2(at.z + back.z * t, 0.0) * 0.003, 0.0).r * 60.0;
	vec3 lit = sky_up * 0.75 + sun_light * clamp(-back.x * sun_to.x * 1.6, 0.0, 0.6);
	vec3 land_ = mix(woods, stone, smoothstep(70.0, 95.0, meets)) * lit;
	land_ = through_air(land_, at + back * min(t, 900.0), at);
	shine = mix(land_, shine, smoothstep(285.0, 300.0, meets));
	float free = sun_free(at, 0.1);
	float graze = pow(1.0 - clamp(dot(-look, face), 0.0, 1.0), 5.0);
	float much = mix(0.04, 0.92, graze);
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) + from_sun(face, free);
	vec3 ground_ = stuff(bed, at.xz, far, max(-look.y, 0.1)) * vec3(0.62, 0.70, 0.62);
	float depth = c0.r + h * 0.06;
	vec3 body = mix(mix(ground_, shoal, smoothstep(0.0, 0.26, depth)), deep, smoothstep(0.12, 0.85, depth));
	vec3 col = mix(body * light, shine, much);
	col += sun_light * free * 0.7 * step(0.5, pow(max(dot(back, sun_to), 0.0), 120.0));
	// foam: long torn streaks that run with the water, thickest behind the crests
	vec3 f = texture(grit, q * vec2(0.62, 0.24)).rgb;
	float n = textureLod(drifting, q * vec2(0.115, 0.022), 0.0).r * 0.62 + textureLod(drifting, q * vec2(0.29, 0.090) + 0.7, 0.0).r * 0.38 + (f.g - 0.22) * 0.75 + h * 0.18;
	float edge = 0.10 * step(depth, 0.10) * step(0.02, hurry);
	float foam = clamp((n - 1.02 + hurry * 0.72 + edge) * 5.0, 0.0, 1.0);
	foam = floor(foam * 3.0 + 0.5) / 3.0;
	col = mix(col, white * (light * 0.80), foam * 0.80);
	ALBEDO = through_air(col, at, eye);
}
