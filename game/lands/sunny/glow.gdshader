// Fireflies: small warm lights that drift over the dry grass at night and go on and off. Each is a square block of dots, never a round star with rays.
// VERTEX: where it is at home, UV: which corner, UV2: its luck (twice).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float much = 0.0;                                     // how many are out, 0 to 1
varying float shine;
varying vec3 at;

void vertex() {
	float l = UV2.x;
	float t = TIME + l * 120.0;
	vec3 p = VERTEX + vec3(1.7 * sin(t * 0.23 + l * 40.0) + 0.5 * sin(t * 0.71), 0.35 * sin(t * 0.41 + l * 9.0), 1.7 * cos(t * 0.19 + l * 23.0) + 0.5 * cos(t * 0.63));
	float far = distance(p, (CAMERA_POSITION_WORLD - land_at));
	shine = smoothstep(0.15, 0.75, sin(t * (0.9 + 0.7 * UV2.y) + l * 70.0)) * step(UV2.y, much) * (1.0 - smoothstep(60.0, 90.0, far));
	float s = max(0.016, far * 0.0034) * step(0.02, shine) * step(0.5, far);
	at = p + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * s;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	ALBEDO = through_air(vec3(0.86, 0.80, 0.34), at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = floor(shine * 4.0 + 0.5) / 4.0;
}
