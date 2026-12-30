// Oiled paper before a small lamp: dull by day, warm when it gets dark.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
uniform float lit = 0.0;                                      // 0 by day, 1 at night: terraces.gd
varying vec3 at;
varying flat float luck;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	luck = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 q = UV - vec2(0.42, 0.30);
	float glow = exp(-dot(q, q) * 3.2) * (0.92 + 0.08 * sin(TIME * 5.0 + luck * 40.0) * sin(TIME * 2.3));
	vec3 paper = vec3(0.34, 0.28, 0.18) * from_sky(vec3(0.0, 0.3, 1.0)) * 0.7;
	vec3 lamp = mix(vec3(0.55, 0.24, 0.06), vec3(1.0, 0.72, 0.34), glow);
	ALBEDO = through_air(mix(paper, lamp, lit), at, (CAMERA_POSITION_WORLD - land_at));
}
