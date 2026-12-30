// Swifts that hunt round the cliffs: from below only two bent dark wings. Each flies its own wide round, dips and climbs, beats its wings a few times and glides.
// Corner: VERTEX x: along the wing (-1 left tip, 1 right tip), z: ahead; UV2 luck and its number.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float much = 1.0;                                     // how many of them are out
uniform vec3 home_a = vec3(88.0, 50.0, -160.0);              // half of them live in the painted wall
uniform vec3 home_b = vec3(18.0, 50.0, 40.0);                 // and half in the hill with the hole
varying vec3 at;

vec3 round_(float t, vec2 luck, vec3 home) {
	float a = t * (0.30 + 0.16 * luck.x) * (fract(luck.y * 7.3) > 0.5 ? 1.0 : -1.0) + luck.y * 40.0;
	float r = 15.0 + 19.0 * fract(luck.x * 5.7) + 9.0 * sin(t * 0.23 + luck.x * 20.0);
	return home + vec3(cos(a) * r, 13.0 * sin(t * 0.31 + luck.y * 60.0) + 5.0 * sin(t * 0.83 + luck.x * 30.0), sin(a) * r * (0.55 + 0.4 * fract(luck.x * 3.1)));
}

void vertex() {
	vec2 luck = UV2;
	vec3 home = fract(luck.y * 13.0) > 0.5 ? home_a : home_b;
	vec3 p = round_(TIME, luck, home);
	vec3 v = round_(TIME + 0.12, luck, home) - p;
	vec3 turn = round_(TIME + 0.24, luck, home) - p - 2.0 * v;
	vec3 ahead = normalize(v);
	vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	vec3 over = normalize(cross(side, ahead) + side * clamp(dot(turn, side) * 60.0, -1.1, 1.1));      // it leans into its bend
	side = normalize(cross(ahead, over));
	float d = distance(p, (CAMERA_POSITION_WORLD - land_at));
	float big = max(0.24, d * 0.0030) * step(luck.x, much);
	float beat = sin(TIME * 34.0 + luck.x * 50.0) * smoothstep(0.1, 0.5, sin(TIME * (0.9 + luck.x) + luck.y * 30.0));
	float w = abs(VERTEX.x);
	at = p + (side * VERTEX.x + ahead * VERTEX.z + over * (0.10 + 0.55 * beat) * w * w) * big;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level) {
		discard;
	}
	ALBEDO = through_air(vec3(0.055, 0.055, 0.060), at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = 1.0;
}
