// A thread of water from a bamboo spout, and the rings where it meets the field below. Corner colour r: 0 the thread (UV: across, down), 1 the rings.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "../light.gdshaderinc"
varying vec3 at;
varying flat vec2 luck;
varying flat float rings;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	luck = INSTANCE_CUSTOM.xy;
	rings = COLOR.r;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	float a;
	float light;
	if (rings > 0.5) {
		vec2 q = (UV - 0.5) * 2.0;
		float r = length(q);
		float w = fract(r * 2.6 - TIME * 1.1 + luck.x);
		float torn = textureLod(drifting, q * 0.13 + luck.y * 7.0 + TIME * 0.02, 0.0).r;      // broken rings, a whole one looks like a sign
		a = smoothstep(0.62, 0.95, w) * smoothstep(0.95, 0.2, r) * 0.42 * smoothstep(0.42, 0.60, torn) + smoothstep(0.26, 0.06, r + (torn - 0.5) * 0.3) * 0.55;
		light = 0.9;
		a *= smoothstep(45.0, 25.0, far);
	} else {
		float fell = sqrt(UV.y + 0.05) * 1.7 - TIME * 1.9 + luck.x * 9.0;
		float n = textureLod(drifting, vec2(UV.x * 0.10 + luck.y * 5.0, fell * 0.33), 0.0).r;
		float x = abs(UV.x * 2.0 - 1.0);
		a = smoothstep(0.0, 0.25, 0.92 - x + (n - 0.5) * (0.6 + 2.0 * UV.y)) * 0.55;
		light = 0.62 + 0.7 * n;
	}
	a = floor(a * 6.0 + 0.5) / 6.0;
	if (a < 0.05) {
		discard;
	}
	float free = sun_free(at, 0.8);
	vec3 look = (at - eye) / far;
	vec3 col = (sky_up * 0.62 + sun_light * free * (0.22 + 0.6 * pow(max(dot(look, sun_to), 0.0), 4.0))) * light;
	ALBEDO = through_air(min(col, vec3(0.92)), at, eye);
	ALPHA = a;
}
