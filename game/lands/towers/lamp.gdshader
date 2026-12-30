// A lamp of woven cane with a small flame in it: by day a basket, at night light falls through every hole of it.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
uniform float level = -1e6;
uniform float lit = 0.0;                                      // 0 by day, 1 at night: towers.gd
uniform float weave = 19.0;
varying vec3 at;
varying vec3 way;
varying float luck;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	luck = INSTANCE_CUSTOM.x;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	float far = distance(at, (CAMERA_POSITION_WORLD - land_at));
	vec3 cane = stuff(weave, UV * 2.0, far, 1.0);
	float lum = dot(cane, GREY);
	float gap = smoothstep(0.24, 0.15, lum) * smoothstep(9.0, 3.0, far);
	float flame = COLOR.g * (0.90 + 0.06 * sin(TIME * 6.0 + luck * 40.0) * sin(TIME * 2.3 + luck * 9.0) + 0.04 * sin(TIME * 11.0 + luck * 17.0));
	vec3 day = cane * (from_sky(way) + from_sun(way, sun_free(at, 1.6)));
	vec3 night = mix(vec3(0.74, 0.34, 0.09), vec3(1.0, 0.70, 0.32), clamp(flame * flame * 1.05 + gap * 0.5, 0.0, 1.0)) * mix(1.0, 0.72 + 1.2 * lum, smoothstep(12.0, 4.0, far));
	ALBEDO = through_air(mix(day, night, lit), at, (CAMERA_POSITION_WORLD - land_at));
}
