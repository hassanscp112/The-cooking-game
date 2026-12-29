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
			+ textureLod(drifting, vec2(UV.x * 0.90 + COLOR.r * 3.0, run * 0.050), 0.0).r * 0.32
			+ textureLod(drifting, vec2(UV.x * 2.60, run * 0.090), 0.0).r * 0.18;
	float edge = 1.0 - pow(abs(x + (textureLod(drifting, vec2(COLOR.r * 9.0, UV.y * 0.021), 0.0).r - 0.5) * 0.9), 1.5);
	float a = smoothstep(0.28, 0.58, edge * 0.95 + (n - 0.5) * 2.0 - (1.0 - full) * 0.8 - (1.0 - COLOR.g) * 0.7);
	a = floor(a * 5.0 + 0.5) / 5.0;
	if (a < 0.05) {
		discard;
	}
	float free = sun_free(at, COLOR.a * 120.0 + 0.8);
	vec3 col = mix(vec3(0.26, 0.120, 0.072), vec3(0.62, 0.385, 0.270), floor(smoothstep(0.43, 0.60, n + COLOR.b * 0.06) * 4.0 + 0.5) / 4.0);
	col *= from_sky(vec3(0.0, 0.4, 0.0)) * 0.82 + sun_light * free * 0.6;
	ALBEDO = through_air(col, at, eye);
	ALPHA = a * 0.94;
}
