// Single things in the caves: lime that hangs or has grown up, stones, lamps, a trunk. They take their light from the air round them.
// Corner colour: how open it lies (r), how much of the second stuff (g).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "cave_light.gdshaderinc"
uniform float level = -1e6;
uniform float which[3];
uniform vec3 tint[3];
uniform vec2 usual = vec2(0.42, 0.10);
uniform float wrapped = 0.0;
uniform float runs = 0.0;                                      // 1: lime, with the same honey runs as on the walls
uniform float glows = 0.0;                                     // how much light comes through its thin end
uniform float flat_ = 0.3;
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying vec3 got;
varying flat vec4 mine;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	got = air_light(at + way * 0.7 - vec3(0.0, runs * 0.8, 0.0));
	mine = INSTANCE_CUSTOM;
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
	vec3 face = normalize(mix(normalize(way), cut, flat_));
	float along = max(dot(-look, face), 0.05);
	vec2 side = wrapped > 0.5 ? UV * 2.0 : side_of(at + mine.x * 31.0, way);
	vec3 col = stuff(which[0], side, far, along) * tint[0];
	float bite = clamp((sqrt(dot(col, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	if (runs > 0.5) {
		float s = side.x + (textureLod(drifting, side * 0.02, 0.0).r - 0.5) * 2.0;
		float run = textureLod(drifting, vec2(s * 0.31, side.y * 0.016), 0.0).r * 0.6 + textureLod(drifting, vec2(s * 0.90, side.y * 0.03 + 0.3), 0.0).r * 0.4;
		run = floor(clamp((run - 0.22) * 2.6, 0.0, 1.0) * 5.0 + 0.5) / 5.0;
		col *= mix(vec3(0.98, 0.92, 0.83), vec3(1.10, 1.11, 1.10), run);
		col = mix(stuff(which[2], side, far, along) * tint[2], col, smoothstep(0.02, 0.45, COLOR.g + bite * 0.5));      // where it begins it still looks like the rock it hangs from
	}
	if (COLOR.g > 0.02 && runs < 0.5) {
		vec3 b = stuff(which[1], side_of(at + mine.x * 17.0, way), far, along) * tint[1];
		float much = COLOR.g * smoothstep(0.16, 0.34, got.x);      // moss only grows where daylight comes
		col = mix(col, b, smoothstep(0.42, 0.58, much - bite * min(much * 6.0, 1.0)));
	}
	col = mix(col, vec3(0.46), plain) * (0.88 + 0.24 * mine.y);
	float n_sun = clamp(dot(face, sun_to) * 0.92 + 0.08, 0.0, 1.0);
	vec3 light = (lit(got, face) + worm_light(at)) * mix(0.35, 1.0, COLOR.r) * (0.90 + 0.16 * face.y);
	light += glows * COLOR.g * lit(got, vec3(0.0, 1.0, 0.0)) * vec3(0.34, 0.30, 0.22);
	light += sun_light * sun_in(at) * mix(n_sun, 0.6, glows * COLOR.g) + from_fire(at, face);
	float under = level - at.y;
	if (under > 0.0) {
		float d = under * (1.0 + 1.0 / max(-look.y, 0.16)) * 0.62;
		col = col * light * exp(-vec3(0.26, 0.050, 0.060) * d) + vec3(0.045, 0.300, 0.310) * light * (1.0 - exp(-d * 0.095));
		light = vec3(1.0);
	}
	ALBEDO = cave_air(calm(col * light), at, eye, got.x);
}
