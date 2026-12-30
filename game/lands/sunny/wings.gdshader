// What flies by day: butterflies over the lavender and swifts high up. Every one is a few triangles in one mesh, and this moves them.
// VERTEX: where it is at home, UV: which corner of it (x out to its two sides, y forward), UV2: its luck, and 0 a butterfly, 1 a swift.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float much = 1.0;                                     // how many of the butterflies are out
varying vec3 at;
varying vec3 paint;

vec3 way(vec3 home, float l, float t) {
	return home + vec3(3.4 * sin(t * 0.31 + l * 40.0) + 0.9 * sin(t * 1.13 + l * 17.0), 0.30 * sin(t * 1.9 + l * 9.0) + 0.16 * sin(t * 4.3 + l * 31.0),
			3.4 * cos(t * 0.27 + l * 23.0) + 0.9 * cos(t * 0.97 + l * 51.0));
}

vec3 round_(vec3 home, float l, float t) {
	float wide = 26.0 + 34.0 * l;
	float a = t * (11.0 + 3.0 * l) / wide + l * 60.0;
	return home + vec3(cos(a) * wide + 9.0 * sin(t * 0.21 + l * 8.0), 7.0 * sin(t * 0.33 + l * 30.0), sin(a) * wide * 0.7 + 9.0 * cos(t * 0.17 + l * 5.0));
}

void vertex() {
	float l = UV2.x;
	float t = TIME + l * 90.0;
	bool swift = UV2.y > 0.5;
	vec3 p = swift ? round_(VERTEX, l, t) : way(VERTEX, l, t);
	vec3 on = (swift ? round_(VERTEX, l, t + 0.08) : way(VERTEX, l, t + 0.08)) - p;
	vec3 ahead = normalize(vec3(on.x, on.y * 0.5, on.z) + vec3(1e-4, 0.0, 0.0));
	vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	vec3 high = cross(side, ahead);
	float far = distance(p, (CAMERA_POSITION_WORLD - land_at));
	vec3 off;
	if (swift) {                                               // a sickle: both wings swept back, no tail to speak of
		float beat = 0.35 * sin(t * 26.0) * smoothstep(0.1, 0.5, sin(t * 0.9 + l * 20.0));
		float s = max(0.42, far * 0.0105);
		side = normalize(side + high * (0.75 + 0.35 * sin(t * 0.4)));
		off = (side * UV.x + ahead * (UV.y - 0.55 * abs(UV.x)) + high * abs(UV.x) * beat) * s;
		paint = vec3(0.075, 0.068, 0.060);
	} else {
		float beat = 0.25 + 1.1 * abs(sin(t * 8.0 + l * 11.0));
		float s = max(0.045, far * 0.0042);
		off = (side * UV.x * cos(beat) + high * abs(UV.x) * sin(beat) + ahead * UV.y) * s;
		off *= step(l, much) * (1.0 - smoothstep(38.0, 46.0, far));
		paint = mix(vec3(0.50, 0.48, 0.38), vec3(0.55, 0.40, 0.17), step(0.62, fract(l * 7.0)));
	}
	at = p + off;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 col = paint * (from_sky(vec3(0.0, 1.0, 0.0)) + sun_light * 0.7 * sun_free(at, 3.0));
	ALBEDO = through_air(col, at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = 1.0;
}
