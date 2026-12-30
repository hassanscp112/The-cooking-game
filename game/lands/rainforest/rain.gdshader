// Warm heavy rain: threads that fall straight down in a box round the eye. Under the leaves fewer come through.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float much = 0.0;
uniform float floor_y = 0.0;
uniform vec3 box = vec3(20.0, 11.0, 20.0);
varying float near;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 mid = eye + vec3(ahead.x, ahead.y * 0.5, ahead.z) * box.x * 0.42;
	float luck = UV2.x;
	vec3 p = VERTEX * box;
	p.y -= TIME * (8.5 + 3.0 * luck);
	vec3 at = mid + mod(p - mid + box * 0.5, box) - box * 0.5;
	float d = distance(at, eye);
	near = d;
	float sky = leafy(at, max(at.y - floor_y, 0.0));
	float on = step(UV2.y, much * mix(0.40, 1.0, sky)) * step(1.0, d);
	vec2 e = abs(at.xz - mid.xz) / (box.xz * 0.5);
	on *= smoothstep(1.0, 0.85, max(e.x, e.y));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), at - eye));
	VERTEX = at + right * UV.x * max(0.0030, d * 0.00115) * on + vec3(0.0, UV.y * (0.10 + 0.16 * luck) * on, 0.0);
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level) {
		discard;
	}
	ALBEDO = sky_up * 0.95 + from_fire((CAMERA_POSITION_WORLD - land_at), vec3(0.0, 1.0, 0.0)) * 0.3;
	ALPHA = 0.55 * smoothstep(12.0, 5.0, near);
}
