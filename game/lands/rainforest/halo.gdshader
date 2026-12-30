// The faint light a troop of glowing mushrooms throws on what stands round it: a soft disc that is added to the picture.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float night = 0.0;
varying float far;
varying vec2 q;

void vertex() {
	q = vec2(UV.x, UV.y * 2.0 - 1.0);
	vec3 mid = (MODEL_MATRIX[3].xyz - land_at) + vec3(0.0, 0.10, 0.0);
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	mid += normalize(eye - mid) * 0.12;
	far = distance(mid, eye);
	float s = 0.95 * step(0.02, night) * step(far, 34.0);
	VERTEX = mid + (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * s - (MODEL_MATRIX[3].xyz - land_at);      // each only stands somewhere, none is turned
}

void fragment() {
	float r = length(q);
	if (r > 1.0 || (CAMERA_POSITION_WORLD.y - land_at.y) < level) {
		discard;
	}
	float a = pow(1.0 - r, 2.0) * night * smoothstep(34.0, 16.0, far);
	a = floor(a * 14.0 + rnd(floor(FRAGCOORD.xy)) * 0.9) / 14.0;
	ALBEDO = vec3(0.075, 0.215, 0.125) * a;
}
