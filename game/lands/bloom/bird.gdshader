// Swifts over the meadow: sickles that shoot about in wide loops. Seen from below each is one bow, its short body lies behind it and nothing crosses it.
// Corner: x along the wing (-1 to 1), z how far back; INSTANCE_CUSTOM: luck.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#include "../light.gdshaderinc"
uniform float awake = 1.0;
varying vec3 at;

vec3 path(vec4 l, float t) {
	float a = t * (0.30 + 0.16 * l.x) + l.y * 40.0;
	float b = t * (0.43 + 0.13 * l.z) + l.w * 40.0;
	return vec3(sin(a) * (26.0 + 30.0 * l.z) + sin(b * 1.7) * 7.0, sin(a * 1.3 + b) * 3.6 + 2.2 * sin(b * 2.1), cos(b) * (22.0 + 26.0 * l.x) + sin(a * 2.3) * 6.0);
}

void vertex() {
	vec4 l = INSTANCE_CUSTOM;
	float t = TIME;
	vec3 mid = (MODEL_MATRIX[3].xyz - land_at);
	vec3 p = path(l, t);
	vec3 v = path(l, t + 0.05) - p;
	vec3 w = path(l, t + 0.30) - path(l, t + 0.25);
	vec3 ahead = normalize(v);
	vec3 turn = cross(ahead, normalize(w));
	vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	vec3 up = normalize(cross(side, ahead));
	float lean = clamp(turn.y * -3.5, -1.0, 1.0);                         // into the bend
	vec3 s = side * cos(lean) + up * sin(lean);
	vec3 u = up * cos(lean) - side * sin(lean);
	float beats = smoothstep(-0.2, 0.5, sin(t * 0.9 + l.y * 30.0));           // some strokes, then it glides
	float flap = sin(t * 34.0 + l.x * 50.0) * 0.30 * beats + 0.10;
	at = mid + p + (s * VERTEX.x - ahead * VERTEX.z + u * (abs(VERTEX.x) * flap + VERTEX.y)) * 0.34;
	if (awake < 0.02) {
		at.y = -900.0;
	}
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	ALBEDO = through_air(vec3(0.075, 0.066, 0.058) * (sky_up * 0.6 + sky_down * 0.4 + sun_light * 0.25), at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = 1.0;
}
