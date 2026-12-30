// Down of the feather grass in the air: single dots that drift with the wind and shine when the sun stands behind them.
// Corner: VERTEX its place in the box round the eye (0 to 1), UV its corner, UV2 luck.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://lands/light.gdshaderinc"
#include "res://lands/steppe/wind.gdshaderinc"
uniform vec3 tint = vec3(1.0);
const vec3 BOX = vec3(34.0, 7.0, 34.0);
varying vec3 at;
varying float there;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 p = VERTEX * BOX;
	float v = 1.6 + 1.6 * UV2.x;
	p.xz += WIND_GO * TIME * v * (0.4 + 0.8 * wind_much);
	p.y += TIME * (0.10 - 0.25 * UV2.y) + 0.35 * sin(TIME * (0.7 + UV2.x) + UV2.y * 40.0);
	p.xz += vec2(-WIND_GO.y, WIND_GO.x) * 0.6 * sin(TIME * (0.5 + 0.4 * UV2.y) + UV2.x * 30.0);
	p = mod(p - eye + BOX * 0.5, BOX) - BOX * 0.5;
	there = smoothstep(17.0, 11.0, length(p.xz)) * smoothstep(1.0, 2.2, length(p)) * smoothstep(3.5, 2.4, abs(p.y));
	at = eye + p;
	float s = max(0.007, length(p) * 0.0029 / max(abs(PROJECTION_MATRIX[1][1]), 0.1));      // never less than a dot, never a tilted one
	at += (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * s;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float behind = pow(max(dot(normalize(at - eye), sun_to), 0.0), 3.0);
	vec3 col = tint * (sky_up * 0.65 + sun_light * sun_free(at, 2.0) * (0.35 + 1.1 * behind) + from_fire(at, normalize(fire_at - at)));
	ALBEDO = through_air(col, at, eye);
	ALPHA = there * (0.45 + 0.5 * behind);
}
