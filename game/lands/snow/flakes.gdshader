// Falling snow: a box of flakes that goes along with the eye. A flake that leaves it on one side comes in again on the other.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;      // it leaves no depth, or every flake would get an ink line

#include "res://lands/light.gdshaderinc"
uniform sampler2D open_map : filter_linear, repeat_disable, hint_default_white;
uniform float level = -1e6;
uniform float much = 0.6;
uniform vec3 box = vec3(17.0, 11.0, 17.0);
varying vec3 at;
varying float near;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 mid = eye + vec3(ahead.x, ahead.y * 0.6, ahead.z) * box.x * 0.40;
	vec3 p = VERTEX * box;
	float luck = UV2.x;
	p.y -= TIME * (0.75 + 0.7 * luck);
	p.xz += vec2(0.86, -0.5) * TIME * (0.5 + 1.1 * blows.z) * (0.8 + 0.4 * luck) + 0.28 * vec2(sin(TIME * (0.8 + luck) + luck * 40.0), cos(TIME * (0.6 + luck) + luck * 70.0));
	at = mid + mod(p - mid + box * 0.5, box) - box * 0.5;
	float d = distance(at, eye);
	near = d;
	float size = max(0.010 * (0.7 + 0.9 * luck), d * 0.0021 * (0.7 + 0.5 * luck));
	vec2 e = abs(at.xz - mid.xz) / (box.xz * 0.5);
	size *= smoothstep(1.0, 0.8, max(e.x, e.y)) * step(UV2.y, much) * step(0.35, d);
	vec2 here = in_near(at.xz);                     // under a roof of rock none falls
	size *= step(0.45, max(textureLod(open_map, here, 0.0).b, step(9.0, at.y)));
	VERTEX = at + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * size;
}

void fragment() {
	if (near < 1.6 && dot(UV, UV) > 1.0 || (CAMERA_POSITION_WORLD.y - land_at.y) < level) {
		discard;
	}
	vec3 col = sky_up * 1.05 + sun_light * 0.30 + from_fire(at, normalize(fire_at - at));
	ALBEDO = through_air(min(col, vec3(0.95)), at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = 0.96;
}
