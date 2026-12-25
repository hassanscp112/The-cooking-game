// The horn panes of a lantern: brightest behind the flame, darker toward the corners. When it is out one sees the yellow horn.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "evening.gdshaderinc"
uniform vec3 colour : source_color = vec3(1.0, 0.66, 0.30);
uniform float glow = 1.0;
varying vec3 at;
varying vec3 here;

void vertex() {
	at = VERTEX;
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float near = 1.0 - smoothstep(0.02, 0.16, length(at - vec3(0.0, -0.26, 0.0)) - 0.04);
	float breath = 0.94 + 0.06 * sin(TIME * 7.0 + sin(TIME * 2.3) * 3.0);
	ALBEDO = colour * mix(0.45, 1.35, near) * glow * breath + vec3(0.44, 0.34, 0.18) * (from_sky(vec3(0.0, 0.6, 0.0)) + sun_light * 0.25 * sun_sees(here));
	FOG = air_to(here, CAMERA_POSITION_WORLD);
}
