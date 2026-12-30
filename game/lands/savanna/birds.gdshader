// Birds a long way off. dots: hundreds of tiny ones that move over the grass as one cloud, each only a dot. Else a few big ones that circle high
// up without a stroke: two wings and nothing between them, for a body with wings would be a cross.
// dots: VERTEX its place in the flock (-1 to 1), UV the corner, UV2 luck. Wings: VERTEX the wing itself, UV2 (which bird, luck).
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float dots = 1.0;
uniform float awake = 1.0;                                   // at night they are gone
uniform vec3 middle = vec3(0.0);
uniform vec3 wide = vec3(80.0, 9.0, 60.0);
uniform float quick = 0.10;
varying vec3 at;
varying float there;

vec3 path(float t) {
	return middle + vec3(sin(t) + 0.32 * sin(t * 2.7 + 1.0), 0.62 * sin(t * 1.9 + 2.0) + 0.38 * sin(t * 4.1), cos(t * 1.31 + 0.4) + 0.28 * sin(t * 3.3)) * wide;
}

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	there = awake;
	if (dots > 0.5) {
		float t = TIME * quick - UV2.x * 0.34;                 // those behind follow those before them
		vec3 c = path(t);
		vec3 go = normalize(path(t + 0.02) - c);
		float swell = 0.75 + 0.45 * sin(TIME * 0.55 + UV2.x * 7.0);
		vec3 off = VERTEX * vec3(7.5, 3.2, 7.5) * swell;
		off += vec3(sin(TIME * 1.3 + UV2.y * 40.0), sin(TIME * 1.7 + UV2.y * 70.0), cos(TIME * 1.1 + UV2.y * 55.0)) * 0.7;
		at = c + off + go * VERTEX.y * 5.0;
		float d = distance(at, eye);
		float flap = 0.65 + 0.35 * sin(TIME * 21.0 + UV2.y * 90.0);
		float size = max(0.075, d * 0.00165) * flap;
		there *= smoothstep(260.0, 160.0, d) * smoothstep(16.0, 28.0, d);
		VERTEX = at + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y * 0.8) * size * step(0.01, there);
	} else {
		float t = TIME * quick * (0.85 + 0.3 * UV2.y) + UV2.x * 6.28;
		float r = 0.45 + 0.55 * fract(UV2.x * 7.7);
		vec3 c = middle + vec3(cos(t) * wide.x * r, wide.y * (UV2.y - 0.5) + 3.0 * sin(TIME * 0.21 + UV2.y * 30.0), sin(t) * wide.z * r);
		vec3 go = normalize(vec3(-sin(t) * wide.x, 0.0, cos(t) * wide.z));
		vec3 side = normalize(cross(go, vec3(0.0, 1.0, 0.0)));
		vec3 up_ = normalize(vec3(0.0, 1.0, 0.0) + side * 0.20);      // it leans into its circle
		side = normalize(cross(go, up_));
		float stroke = smoothstep(0.93, 1.0, sin(TIME * 0.5 + UV2.y * 60.0)) * sin(TIME * 9.0 + UV2.y * 20.0) * 0.35;
		at = c + side * VERTEX.x + up_ * (VERTEX.y + abs(VERTEX.x) * stroke) + go * VERTEX.z;
		VERTEX = at;
	}
}

void fragment() {
	vec3 look = normalize(at - (CAMERA_POSITION_WORLD - land_at));
	vec3 col = vec3(0.115, 0.095, 0.080) * (from_sky(vec3(0.0, 0.2, 0.0)) + sun_light * 0.35);
	ALBEDO = mix(through_air(col, at, (CAMERA_POSITION_WORLD - land_at)), col, 0.35);
	ALPHA = there * 0.95;
	if (there < 0.02) {
		discard;
	}
}
