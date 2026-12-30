// Fine warm rain: thin threads that fall nearly straight in a box round the eye. None of it falls under the rock of the hollow way.
// (from lands/rainforest/rain.gdshader). Corner: VERTEX its place in the box (0 to 1), UV its corner, UV2 luck and its number.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float much = 0.0;
uniform vec3 box = vec3(22.0, 12.0, 22.0);
uniform vec4 dry = vec4(-107.5, 112.0, 6.6, 49.0);            // the hollow way: its middle (x, z), half as wide and half as long as it is
varying float near;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 mid = eye + vec3(ahead.x, ahead.y * 0.5, ahead.z) * box.x * 0.42;
	float luck = UV2.x;
	vec3 p = VERTEX * box;
	p.y -= TIME * (7.0 + 3.0 * luck);
	p.x += TIME * 0.5;
	vec3 at = mid + mod(p - mid + box * 0.5, box) - box * 0.5;
	float d = distance(at, eye);
	near = d;
	float on = step(UV2.y, much) * step(1.0, d) * step(0.0, at.y);
	vec2 e = abs(at.xz - mid.xz) / (box.xz * 0.5);
	on *= smoothstep(1.0, 0.85, max(e.x, e.y));
	on *= 1.0 - step(abs(at.x - dry.x), dry.z) * step(abs(at.z - dry.y), dry.w) * step(at.y, 14.0);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), at - eye));
	VERTEX = at + right * UV.x * max(0.0026, d * 0.00115) * on + vec3(0.07, 1.0, 0.0) * UV.y * (0.08 + 0.15 * luck) * on;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level) {
		discard;
	}
	ALBEDO = sky_up * 0.95 + from_fire((CAMERA_POSITION_WORLD - land_at), vec3(0.0, 1.0, 0.0)) * 0.3;
	ALPHA = 0.42 * smoothstep(13.0, 5.0, near);
}
