// The rock of the caves, inside and round the mouths: pale limestone, lime that water has laid over it in runs, moss where daylight falls, a trodden way, and what lies under clear water.
// Corner colour: light from the sky (r) and from the lamps (g), as roots, moss (b), the way (a). UV: lime (x), silt on the ground of a pool (y).
// CUSTOM0 and CUSTOM1: sun by way of the walls at eight hours (inside), or the sun itself (outside).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "cave_light.gdshaderinc"
uniform float level = -1e6;
uniform float which[7];                                       // rock, lime, moss, way, silt, rock outside, way outside
uniform vec3 tint[7];
uniform vec2 usual = vec2(0.42, 0.10);
uniform float outside = 0.0;
uniform float plain = 0.0;
uniform float flat_ = 0.12;
uniform vec4 dress_east = vec4(5.0, 0.92, 0.84, 0.86);       // what lies on the rock outside, the same as on the neighbour's ground: tile and tint. At the east mouth
uniform vec4 dress_west = vec4(7.0, 0.92, 0.88, 0.72);       // and at the west one
uniform vec3 clear = vec3(0.26, 0.050, 0.060);                // how fast water swallows red, green and blue
uniform vec3 water_glow = vec3(0.045, 0.300, 0.310);
varying vec3 at;
const vec3 STONE_MEAN = vec3(0.434, 0.374, 0.287);
varying vec3 way;
varying float bounced;
varying float straight;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = NORMAL;
	bounced = dot(CUSTOM0, hours_a) + dot(CUSTOM1, hours_b);
	straight = UV2.x;
}

float weave(vec2 p) {                                          // light that waves have gathered into a net
	float a = textureLod(drifting, p * 0.13 + vec2(TIME * 0.012, TIME * 0.007), 0.0).r;
	float b = textureLod(drifting, p.yx * 0.17 - vec2(TIME * 0.010, -TIME * 0.009) + 0.4, 0.0).r;
	return pow(1.0 - clamp(abs(a - b) * 9.0, 0.0, 1.0), 2.0);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level && at.y < level - 0.2) {             // a hand's breadth more than there is, or the sky shows along the shore
		discard;
	}
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 cut = mat3(INV_VIEW_MATRIX) * normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cut *= sign(dot(cut, way) + 1e-5);
	vec3 round_ = normalize(way);
	vec3 face = normalize(mix(round_, cut, flat_));
	float along = max(dot(-look, face), 0.05);
	vec2 side = side_of(at, round_);
	float weather = outside > 0.5 ? 1.0 : max(UV2.y, smoothstep(22.8, 25.0, at.y + 0.6 * sin(at.x * 0.9) * sin(at.z * 1.1)));               // towards the mouths the smooth wall turns into weathered rock
	vec3 a = weather < 0.98 ? stuff(which[0], side, far, along) * tint[0] : vec3(0.0);
	a = mix(STONE_MEAN * tint[0], a, 0.68);                    // calmer than the photo
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	if (weather > 0.02) {
		vec3 b = stuff(which[5], side, far, along) * tint[5];
		bite = weather < 0.98 ? bite : clamp((sqrt(dot(b, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
		a = mix(a, b, weather < 0.98 ? smoothstep(0.42, 0.58, weather - bite) : 1.0);
	}
	if (outside < 0.5) {                                       // the beds of the old sea floor, a little lighter and darker one over the other
		float bed = textureLod(drifting, vec2(at.y * 0.105 + 0.018 * bite, 0.61) + at.xz * 0.0016, 0.0).r * 0.6 + textureLod(drifting, vec2(at.y * 0.37, 0.23) + at.zx * 0.004, 0.0).r * 0.4;
		a *= mix(vec3(0.84, 0.82, 0.79), vec3(1.10, 1.10, 1.09), floor(clamp((bed - 0.26) * 2.6, 0.0, 1.0) * 4.0 + 0.5) / 4.0) * mix(1.0, 1.04, step(0.5, bed));
	}
	vec3 col = a;
	float steep = 1.0 - abs(round_.y);
	float lime = UV.x;
	float wet = 0.0;
	if (lime > 0.02) {                                         // lime: smooth, ivory to honey, in runs that follow the water down
		vec3 b = stuff(which[1], side * vec2(1.0, mix(1.0, 0.35, steep)), far, along) * tint[1];
		float s = side.x + (textureLod(drifting, side * 0.02, 0.0).r - 0.5) * 2.0;
		float run = textureLod(drifting, vec2(s * 0.155, side.y * 0.011), 0.0).r * 0.62 + textureLod(drifting, vec2(s * 0.52, side.y * 0.024 + 0.3), 0.0).r * 0.38;
		run = floor(clamp((run - 0.22) * 2.6, 0.0, 1.0) * 5.0 + 0.5) / 5.0;
		b *= mix(vec3(0.98, 0.91, 0.81), vec3(1.10, 1.11, 1.10), mix(0.62, run, 0.35 + 0.65 * steep));
		float on = smoothstep(0.42, 0.58, lime - bite * 0.9);
		col = mix(col, b, on);
		wet = on * smoothstep(0.55, 0.25, run);
	}
	if (UV.y > 0.02) {
		col = mix(col, stuff(which[4], at.xz, far, along) * tint[4], smoothstep(0.42, 0.58, UV.y - bite));
	}
	if (COLOR.a > 0.02) {
		vec3 b = stuff(which[3], at.xz, far, along) * tint[3];
		if (weather > 0.3) {
			b = mix(b, stuff(which[6], at.xz, far, along) * tint[6], smoothstep(0.55, 0.80, weather - bite * 0.6));
		}
		col = mix(col, b, smoothstep(0.42, 0.58, COLOR.a - bite * min(COLOR.a * 6.0, 1.0)));
	}
	if (COLOR.b > 0.02) {
		vec3 b = stuff(which[2], side, far, along) * tint[2];
		if (weather > 0.3) {
			vec4 dress = at.x > -20.0 ? dress_east : dress_west;
			b = mix(b, stuff(dress.x, side, far, along) * dress.yzw, smoothstep(0.55, 0.80, weather - bite * 0.6));
		}
		col = mix(col, b, smoothstep(0.42, 0.58, COLOR.b - bite * 1.5 * min(COLOR.b * 6.0, 1.0) * min((1.0 - COLOR.b) * 5.0, 1.0)));
		wet *= 1.0 - COLOR.b;
	}
	col = mix(col, vec3(0.46), plain);
	vec3 light;
	float open = COLOR.r;
	float n_sun = clamp(dot(face, sun_to) * 0.92 + 0.08, 0.0, 1.0);
	float direct;
	if (outside > 0.5) {
		direct = bounced * bounced;
		light = from_sky(face) * max(mix(open, open * open, 0.5), 0.55 * smoothstep(9.0, 0.0, min(distance(at.xz, gate_east.xy), distance(at.xz, gate_west.xy)) - 8.0)) + sun_light * direct + lamp_light * COLOR.g * 0.6;
	} else {
		direct = max(sun_in(at), sun_through_gates(at) * smoothstep(0.02, 0.25, straight)) * n_sun;
		light = lit(vec3(COLOR.rg, bounced), face) * mix(1.0, turned_to_day(at, face), clamp(open * 3.0, 0.0, 1.0)) + worm_light(at);
		light = mix(light, from_sky(face) * max(mix(open, open * open, 0.5), 0.62), max(at_gates(at), smoothstep(0.30, 0.90, weather)));      // at the mouths the light is the open land's: slowly, or a bright rim shows
	}
	float under = level - at.y;
	if (outside < 0.5 && under > -0.35) {
		float deep = max(under, 0.0);
		col *= mix(1.0, 0.66, smoothstep(-0.30 + 0.12 * bite, -0.02, under));      // wet stone is darker
		if (under > 0.0) {
			direct *= 0.62 + 0.85 * weave(at.xz + at.y * 0.4) * smoothstep(0.0, 0.5, deep);
			light += sun_light * direct;
			float d = deep * (1.0 + 1.0 / max(-look.y, 0.16)) * 0.62;
			vec3 through = exp(-clear * d);
			vec3 glow = water_glow * (lit(vec3(COLOR.rg, bounced), vec3(0.0, 1.0, 0.0)) + worm_light(at) * 1.6 + sun_light * direct * 0.35);
			col = col * light * through + glow * (1.0 - exp(-d * 0.095));
			light = vec3(1.0);
			direct = 0.0;
		} else {
			light += sun_light * direct;
		}
	} else if (outside < 0.5) {
		light += sun_light * direct;
	}
	light += from_fire(at, face);
	col = calm(col * light);
	ALBEDO = outside > 0.5 ? through_air(col, at, eye) : cave_air(col, at, eye, open);
}
