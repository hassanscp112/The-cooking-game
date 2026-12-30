// Dust that hangs in the shafts of daylight. A box of motes that goes along with the eye; only where the sun gets to them they are seen.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

#include "../light.gdshaderinc"
#include "cave_light.gdshaderinc"
uniform float level = -1e6;
varying flat float bright;

void vertex() {
	const vec3 box = vec3(22.0, 13.0, 22.0);
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 mid = eye - INV_VIEW_MATRIX[2].xyz * 9.0;
	vec3 p = VERTEX * box;
	float luck = UV2.x;
	p += vec3(sin(TIME * 0.11 + luck * 50.0) * 0.8, -TIME * (0.015 + 0.03 * luck), cos(TIME * 0.09 + luck * 80.0) * 0.8);
	vec3 at = mid + mod(p - mid + box * 0.5, box) - box * 0.5;
	float far = distance(at, eye);
	vec4 q = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + land_at, 1.0);
	vec2 half_ = VIEWPORT_SIZE * 0.5;
	bright = sun_in(at) * smoothstep(20.0, 9.0, far) * step(0.6, far) * (0.4 + 0.6 * luck) * step(level, at.y) * step(level, eye.y);
	if (bright < 0.02) {
		q = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		q.xy = (floor(q.xy / q.w * half_) + UV) / half_ * q.w;
	}
	POSITION = q;
}

void fragment() {
	ALBEDO = sun_light * vec3(1.0, 0.95, 0.80) * bright * 0.42;
}
