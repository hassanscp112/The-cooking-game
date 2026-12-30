// A fish has touched the water from below: two or three rings that grow and go. Each sheet lies somewhere else every time.
// Lucky numbers: when (x), where (y, z).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float much = 1.0;
uniform float level = -1e6;
varying vec3 at;
varying float age;

void vertex() {
	vec4 mine = INSTANCE_CUSTOM;
	float t = TIME / mix(9.0, 17.0, mine.x) + mine.x * 7.0;
	float turn = floor(t);
	age = fract(t) * mix(9.0, 17.0, mine.x);
	vec2 o = vec2(fract(sin(turn * 12.9898 + mine.y * 78.2) * 43758.5), fract(sin(turn * 39.346 + mine.z * 11.1) * 24634.6)) - 0.5;
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at) + vec3(o.x * 30.0, 0.0, o.y * 22.0);
	at = foot + vec3(VERTEX.x, 0.0, VERTEX.y) * 5.2;
	if (age > 5.5 || much < 0.01) {
		at = foot;
	}
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float r = length(UV - 0.5) * 5.2;
	float front = 0.12 + age * 0.45;
	float w = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = front - float(i) * 0.34;
		w += k > 0.05 ? smoothstep(0.075, 0.02, abs(r - k)) * (1.0 - 0.28 * float(i)) : 0.0;
	}
	w *= smoothstep(5.5, 1.0, age) * smoothstep(2.6, 2.0, r);
	w = floor(w * 5.0 + 0.5) / 5.0;
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (w < 0.05 || eye.y < level) {
		discard;
	}
	ALBEDO = through_air(sky_up * 0.62 + air_glow * 0.4, at, eye);
	ALPHA = w * 0.34 * smoothstep(110.0, 50.0, distance(at, eye));
}
