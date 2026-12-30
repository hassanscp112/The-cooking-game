// Small fish in the lagoon, a few shoals that wander round the corals. The shader swims them, no script moves them.
// Each one: MODEL_MATRIX its shoal's middle; luck x, y: its place in the shoal, z: how it differs in time, w: its kind.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "coast.gdshaderinc"
varying vec3 at;
varying vec3 way;
varying flat float kind;

vec2 path(float t, vec2 foot) {                              // where the shoal is after t seconds
	return foot + vec2(sin(t * 0.24) * 3.6 + sin(t * 0.15 + foot.x) * 1.8, sin(t * 0.20 + 1.3) * 3.0 + cos(t * 0.13 + foot.y) * 1.8);
}

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec4 l = INSTANCE_CUSTOM;
	float t = TIME * 1.0 + foot.x * 3.0 - l.z * 0.8;
	vec2 a = path(t, foot.xz);
	vec2 b = path(t + 0.25, foot.xz);
	vec2 d = normalize(b - a + 1e-4);
	d = normalize(d + 0.25 * vec2(sin(t * 1.7 + l.x * 9.0), cos(t * 1.3 + l.y * 9.0)));
	float r = length(MODEL_MATRIX[0].xyz);
	vec3 v = VERTEX * r;
	v.z += sin(TIME * 13.0 + l.x * 20.0 + v.x / r * 14.0) * 0.012 * r * smoothstep(0.10, -0.2, v.x / r) * 2.0;
	vec2 place = a + (l.xy - 0.5) * vec2(3.4, 2.4) + 0.10 * vec2(sin(t * 2.3 + l.x * 30.0), cos(t * 1.9 + l.y * 30.0));
	at = vec3(place.x + d.x * v.x - d.y * v.z, foot.y + v.y + (l.x - 0.5) * 0.22, place.y + d.y * v.x + d.x * v.z);
	at.y = max(at.y, coast_at(at.xz).r + 0.12);
	way = normalize(vec3(d.x * NORMAL.x - d.y * NORMAL.z, NORMAL.y, d.y * NORMAL.x + d.x * NORMAL.z));
	kind = l.w;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (at.y > -0.05) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	vec3 col = kind < 0.5 ? mix(vec3(0.34, 0.42, 0.46), vec3(0.030, 0.055, 0.075), COLOR.g) : mix(vec3(0.16, 0.15, 0.12), vec3(0.86, 0.56, 0.08), COLOR.g);
	float free = sun_free(at, 0.5);
	col *= from_sky(way) + from_sun(normalize(way + vec3(0.0, 0.6, 0.0)), free) * (0.8 + dance(at.xz, -at.y));
	col = in_water(col, -at.y, look, 0.0, from_sky(vec3(0.0, 1.0, 0.0)) + from_sun(vec3(0.0, 1.0, 0.0), free));
	ALBEDO = through_air(col, at, eye);
}
