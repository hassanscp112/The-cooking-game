// Rain, and afterwards single drops from the leaves. Each quad is a thin streak that turns to the eye.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "light.gdshaderinc"
const vec3 BOX = vec3(16.0, 11.0, 16.0);
varying float show;

void vertex() {
	vec4 me = INSTANCE_CUSTOM;
	float raining = wood_wet.y;
	float much = max(raining, 0.045 * smoothstep(0.3, 0.7, wood_wet.x));
	float speed = mix(7.5, 9.5, me.y);
	float t = wood_wet.w * speed / BOX.y + me.y * 17.0;
	vec3 cell = vec3(me.x, 1.0 - fract(t), me.z) * BOX;
	cell.xz += fract(sin(floor(t) * vec2(12.99, 78.23) + me.xz * 91.0) * 43758.5) * BOX.xz;      // never twice down the same way
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 at = vec3(eye.x + mod(cell.x - eye.x, BOX.x) - BOX.x * 0.5, eye.y - 3.0 + cell.y, eye.z + mod(cell.z - eye.z, BOX.z) - BOX.z * 0.5);
	float away = length(at.xz - eye.xz);
	show = step(me.w, much) * smoothstep(0.5, 1.4, away) * mix(0.9, 0.55, raining);
	vec3 beside = normalize(vec3(at.z - eye.z, 0.0, eye.x - at.x) + vec3(1e-4));
	float wide = 0.0035 + 0.0011 * away;
	at += beside * VERTEX.x * wide + vec3(0.0, VERTEX.y * mix(0.10, 0.34, raining), 0.0);
	POSITION = show > 0.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0) : vec4(0.0, 0.0, 9.0, 1.0);
}

void fragment() {
	ALBEDO = shown(wood_up * vec3(0.55, 0.60, 0.60));
	ALPHA = show * 0.42 * (1.0 - abs(UV.y * 2.0 - 1.0));
}
