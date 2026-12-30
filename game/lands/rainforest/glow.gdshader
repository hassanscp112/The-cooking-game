// Small mushrooms. Some kinds of the real forest shine green at night, faintly, all by themselves (Mycena, Filoboletus): cold light from rotting wood.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float night = 0.0;
uniform vec3 cap = vec3(0.60, 0.46, 0.30);
uniform vec3 other = vec3(0.70, 0.62, 0.46);
uniform vec3 shines = vec3(0.30, 0.78, 0.42);
varying vec3 at;
varying vec3 way;
varying float up;
varying flat vec2 luck;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = max(at.y - (MODEL_MATRIX[3].y - land_at.y), 0.0);
	luck = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level) {
		discard;
	}
	float sky = leafy(at, up);
	float free = sun_free(at, up + 0.2);
	vec3 col = mix(cap, other, luck.x) * (0.62 + 0.36 * luck.y);
	col *= from_sky(way) * under_leaves(sky) * COLOR.r + from_sun(way, free) + from_fire(at, way);
	float mine = step(0.38, luck.x) * night * (0.75 + 0.25 * sin(TIME * 0.5 + luck.y * 30.0));
	col += shines * mine * mix(1.0, 0.55, COLOR.r) * 0.80;      // brightest under the cap, where its gills are
	ALBEDO = through_leaves(col, at, eye, sky);
}
