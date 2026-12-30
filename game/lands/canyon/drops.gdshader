// Rain: a box of thin streaks that goes along with the eye. One that leaves it on one side comes in again on the other.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform sampler2D open_map : filter_linear, repeat_disable, hint_default_white;
uniform float level = -1e6;
uniform float full = 0.0;
uniform vec3 box = vec3(19.0, 12.0, 19.0);
varying vec3 at;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 mid = eye + vec3(ahead.x, ahead.y * 0.6, ahead.z) * box.x * 0.40;
	float luck = UV2.x;
	vec3 fall = vec3(1.1 + 1.4 * blows.z, -11.0 - 3.0 * luck, -0.7);
	vec3 p = VERTEX * box + fall * TIME;
	at = mid + mod(p - mid + box * 0.5, box) - box * 0.5;
	float d = distance(at, eye);
	vec3 along = normalize(fall);
	vec3 wide = normalize(cross(along, at - eye));
	vec2 e = abs(at.xz - mid.xz) / (box.xz * 0.5);
	float size = smoothstep(1.0, 0.8, max(e.x, e.y)) * step(UV2.y, full) * step(0.9, d);
	at += (wide * UV.x * max(0.0030, d * 0.00100) + along * UV.y * (0.20 + 0.14 * luck)) * size;
	VERTEX = at;
}

void fragment() {
	vec3 col = sky_up * 0.95 + sun_light * 0.20 + from_fire(at, normalize(fire_at - at));
	ALBEDO = through_air(min(col, vec3(0.80)), at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = 0.30;
}
