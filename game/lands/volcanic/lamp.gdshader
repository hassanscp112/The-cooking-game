// A small pane with a lamp behind it: dull glass by day, warm when it gets dark. After terraces/lamp.gdshader.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
uniform float lit = 0.0;                                      // 0 by day, 1 at night: volcanic.gd
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV - vec2(0.42, 0.30);
	float glow = exp(-dot(q, q) * 2.6) * (0.92 + 0.08 * sin(TIME * 5.0) * sin(TIME * 2.3));
	vec3 pane = vec3(0.16, 0.18, 0.19) * from_sky(vec3(0.0, 0.6, 0.8)) + air * 0.12 * step(0.55, UV.y + UV.x * 0.3);
	vec3 lamp = mix(vec3(0.60, 0.27, 0.07), vec3(1.0, 0.74, 0.36), glow);
	ALBEDO = through_air(mix(pane, lamp, lit), at, (CAMERA_POSITION_WORLD - land_at));
}
