// Rain at sea: threads that the wind drives aslant, in a box that goes with the eye. VERTEX: its place in the box (0 to 1), UV: which end, UV2: luck.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "../light.gdshaderinc"
#include "waves.gdshaderinc"
uniform float raining = 0.0;
uniform vec3 box = vec3(22.0, 12.0, 22.0);
varying float near;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	vec3 mid = eye - INV_VIEW_MATRIX[2].xyz * vec3(1.0, 0.4, 1.0) * box.x * 0.40;
	vec3 falls = vec3(wind_to.x * wind * 0.62, -8.5 - 2.5 * UV2.x, wind_to.y * wind * 0.62);
	vec3 p = VERTEX * box + falls * clock;
	vec3 at = mid + mod(p - mid + box * 0.5, box) - box * 0.5;
	float d = distance(at, eye);
	near = d;
	float on = step(UV2.y, raining) * step(0.9, d);
	vec3 way = normalize(falls);
	vec3 right = normalize(cross(way, at - eye));
	at += right * UV.x * max(0.0032, d * 0.0012) * on + way * UV.y * (0.14 + 0.20 * UV2.x + 0.008 * wind) * on;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	ALBEDO = sky_up * 0.80 + air * 0.25;
	ALPHA = 0.42 * smoothstep(14.0, 5.0, near);
}
