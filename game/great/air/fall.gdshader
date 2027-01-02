// Single leaves that let go and come down: hardly one in summer, many in an October gust. They tumble, drift with the wind, lie for a moment and are gone.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "light.gdshaderinc"
const vec3 BOX = vec3(26.0, 13.0, 26.0);
varying vec3 at;
varying vec3 face;
varying vec3 col;

mat3 turned(vec3 a, float w) {
	float c = cos(w);
	float s = sin(w);
	return mat3(vec3(c + a.x * a.x * (1.0 - c), a.y * a.x * (1.0 - c) + a.z * s, a.z * a.x * (1.0 - c) - a.y * s),
			vec3(a.x * a.y * (1.0 - c) - a.z * s, c + a.y * a.y * (1.0 - c), a.z * a.y * (1.0 - c) + a.x * s),
			vec3(a.x * a.z * (1.0 - c) + a.y * s, a.y * a.z * (1.0 - c) - a.x * s, c + a.z * a.z * (1.0 - c)));
}

void vertex() {
	vec4 me = INSTANCE_CUSTOM;
	vec3 eye = CAMERA_POSITION_WORLD;
	float t = wood_wet.w / mix(11.0, 17.0, me.y) + me.z * 31.0;      // one way down and a little rest
	float one = floor(t);
	float k = min(fract(t) / 0.8, 1.0);
	vec2 cell = fract(sin(one * vec2(12.99, 78.23) + me.xz * 91.0) * 43758.5) * BOX.xz;
	vec2 start = eye.xz + mod(cell - eye.xz, BOX.xz) - BOX.xz * 0.5;
	float w = wood_wet.w;
	float much = min(gust_at(start), 1.0) * (0.03 + 1.1 * sqrt(wood_year.y) + 0.15 * wood_year.x);
	float high = bed_at(start).r + BOX.y * (1.0 - k);
	at = vec3(start.x, high, start.y);
	float free = 1.0 - smoothstep(0.93, 1.0, k);
	at.xz += wood_gust.xy * k * mix(0.6, 5.0, clamp(wood_gust.w, 0.0, 1.0)) + vec2(sin(w * 1.3 + me.x * 40.0), cos(w * 1.1 + me.y * 40.0)) * 0.45 * free;
	at.y = max(at.y, bed_at(at.xz).r + 0.015);
	float turns = mix(me.x * 6.28, w * mix(1.5, 3.4, me.y) + me.x * 40.0, free);
	mat3 m = turned(normalize(vec3(me.x - 0.5, 0.35 + 2.0 * (1.0 - free), me.z - 0.5)), turns);
	float away = length(at - eye);
	float wide = mix(0.045, 0.075, me.z) + 0.0012 * away;
	at += m * vec3(VERTEX.x * 0.62, 0.05 * abs(VERTEX.x) * wide, VERTEX.y) * wide;
	face = m * vec3(0.0, 1.0, 0.0);
	col = by_dark(mix(autumn(vec3(0.075, 0.095, 0.022), me.y, me.x), vec3(0.20, 0.115, 0.040), step(0.75 - 0.5 * wood_year.y, me.y)));
	bool there = fract(me.w * 7.0 + me.x + one * 0.37) < much && away > 0.6;
	POSITION = there ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0) : vec4(0.0, 0.0, 9.0, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	if (abs(q.x) > (1.0 - q.y * q.y) * 0.95) {                 // a beech leaf: pointed at both ends
		discard;
	}
	vec3 n = normalize(face);
	n = dot(n, CAMERA_POSITION_WORLD - at) < 0.0 ? -n : n;
	float l = dot(n, wood_sun_to);
	vec3 c = col * (1.0 - 0.3 * step(abs(q.x), 0.12)) * (from_sky(n, max(sky_at(at), 0.35)) + wood_sun * sun_through(at) * clouded(at) * (max(l, 0.0) + 0.55 * max(-l, 0.0)));
	vec4 air = air_to(at, CAMERA_POSITION_WORLD);
	ALBEDO = shown(mix(c, air.rgb, air.a));
}
