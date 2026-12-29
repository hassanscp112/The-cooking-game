// When it pours, the rain gathers on the flat land and comes over the rim, red with earth, from ledge to ledge.
// UV: across (0 to 1), metres down along the rock. Corner colour: its luck (r), how flat it lies there (b), how high over the ground (a, 0 to 1 is 0 to 120).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float full = 0.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (full < 0.02) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	float x = UV.x * 2.0 - 1.0;
	float run = UV.y - TIME * 7.5;
	float n = textureLod(drifting, vec2(UV.x * 0.21 + COLOR.r * 5.0, run * 0.030), 0.0).r * 0.50
			+ textureLod(drifting, vec2(UV.x * 0.63 + COLOR.r * 3.0, run * 0.070), 0.0).r * 0.32
			+ textureLod(drifting, vec2(UV.x * 1.70, run * 0.170), 0.0).r * 0.18;
	float edge = 1.0 - pow(abs(x + (textureLod(drifting, vec2(COLOR.r * 9.0, UV.y * 0.021), 0.0).r - 0.5) * 0.9), 1.5);
	float a = smoothstep(0.28, 0.58, edge * 0.80 + (n - 0.5) * 1.3 - (1.0 - full) * 0.8);
	a = floor(a * 5.0 + 0.5) / 5.0;
	if (a < 0.05) {
		discard;
	}
	float free = sun_free(at, COLOR.a * 120.0 + 0.8);
	vec3 col = mix(vec3(0.30, 0.145, 0.090), vec3(0.60, 0.42, 0.32), smoothstep(0.42, 0.68, n + COLOR.b * 0.12));
	col *= from_sky(vec3(0.0, 0.4, 0.0)) * 1.15 + sun_light * free * 0.6;
	ALBEDO = through_air(col, at, eye);
	ALPHA = a * 0.94;
}
