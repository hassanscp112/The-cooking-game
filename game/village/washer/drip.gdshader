// Drops. One card each: it swells at the tip, falls, and then lies on the water as a ring that opens. Custom data: its own beginning (r), every how many seconds (g),
// how far it falls (b).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../../look/evening.gdshaderinc"
uniform float bright = 0.6;
varying float ring;
varying vec3 at;

void vertex() {
	float every = INSTANCE_CUSTOM.g, deep = INSTANCE_CUSTOM.b;
	float t = fract(TIME / every + INSTANCE_CUSTOM.r) * every;
	float falls = sqrt(2.0 * deep / 9.8);
	float hangs = every - falls - 0.7;
	vec3 w = MODEL_MATRIX[3].xyz;
	ring = 0.0;
	if (t < hangs + falls) {
		float d = max(t - hangs, 0.0);
		w.y -= 4.9 * d * d;
		float s = 0.022 * smoothstep(0.2, 1.0, t / hangs);
		vec4 v = VIEW_MATRIX * vec4(w, 1.0);
		v.xy += VERTEX.xy * vec2(s, s * (1.0 + min(d * 6.0, 2.2)));
		POSITION = PROJECTION_MATRIX * v;
	} else {
		ring = clamp((t - hangs - falls) / 0.7, 0.01, 1.0);
		w += vec3(VERTEX.x, 0.0, VERTEX.y) * (0.05 + 0.30 * ring);
		w.y += 0.008 - deep;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	}
	at = w;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	if (ring > 0.0 ? (abs(r - 0.85) > 0.13 || ring > 0.9) : r > 1.0) {
		discard;
	}
	ALBEDO = vec3(0.62, 0.68, 0.68) * bright * (1.0 - 0.6 * ring);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
