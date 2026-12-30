// Down of the reeds that floats in a low sun, and at night fireflies along the water. A box of them goes along with the eye.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float much = 0.5;
uniform float night = 0.0;
uniform vec3 box = vec3(26.0, 6.0, 26.0);
varying vec3 at;
varying flat float shine;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 mid = vec3(eye.x, 2.6, eye.z) + vec3(ahead.x, 0.0, ahead.z) * box.x * 0.42;
	float luck = UV2.x;
	vec3 p = VERTEX * box;
	p.y += 0.35 * sin(TIME * (0.25 + 0.2 * luck) + luck * 50.0) - TIME * 0.05 * (1.0 - night);
	p.xz += vec2(0.88, 0.47) * TIME * mix(0.42 + 0.3 * luck, 0.03, night) + mix(0.25, 0.7, night) * vec2(sin(TIME * (0.4 + luck * 0.5) + luck * 40.0), cos(TIME * (0.3 + luck * 0.6) + luck * 70.0));
	at = mid + mod(p - mid + box * 0.5, box) - box * 0.5;
	at.y = mix(at.y, 0.35 + (at.y + 0.4) * 0.35, night);
	float d = distance(at, eye);
	shine = mix(1.0, smoothstep(0.15, 0.75, sin(TIME * (0.7 + luck) + luck * 90.0)) * step(luck, 0.62), night);
	float size = max(0.009, d * mix(0.0017, 0.0027, night)) * step(UV2.y, much) * step(0.9, d) * step(0.05, shine);
	vec2 e = abs(at.xz - mid.xz) / (box.xz * 0.5);
	size *= step(max(e.x, e.y), 0.96);
	VERTEX = at + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * size;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level) {
		discard;
	}
	vec3 look = normalize(at - (CAMERA_POSITION_WORLD - land_at));
	float through = pow(max(dot(look, sun_to), 0.0), 3.0);
	vec3 day = sky_up * 0.75 + sun_light * sun_free(at, 1.5) * (0.35 + 1.1 * through);
	ALBEDO = mix(min(day, vec3(1.0)), vec3(0.86, 0.95, 0.38), night);
	ALPHA = mix(0.45 + 0.5 * through, shine, night);
}
