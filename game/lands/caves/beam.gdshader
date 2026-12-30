// Daylight in the air of the great hall: along the way the eye looks, it asks a few times whether the sun gets there through the holes in the roof.
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled;

#include "../light.gdshaderinc"
#include "cave_light.gdshaderinc"
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 lo;
uniform vec3 hi;
uniform float thick = 0.024;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	vec3 a = (lo - eye) / look;
	vec3 b = (hi - eye) / look;
	vec3 n = min(a, b);
	vec3 f = max(a, b);
	float from = max(max(max(n.x, n.y), n.z), 0.0);
	float to = min(min(f.x, f.y), f.z);
	float raw = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	to = min(to, length(v.xyz / v.w));
	if (to <= from) {
		discard;
	}
	const int MANY = 14;
	float gap = (to - from) / float(MANY);
	vec2 dot_ = floor(SCREEN_UV * VIEWPORT_SIZE);
	float t = from + gap * fract(52.9829189 * fract(dot(dot_, vec2(0.06711056, 0.00583715))));
	float sum = 0.0;
	for (int i = 0; i < MANY; i++) {
		vec3 q = eye + look * t;
		float dust = 0.55 + 0.9 * textureLod(drifting, q.xz * 0.035 + vec2(q.y * 0.03, TIME * 0.006), 0.0).r;
		sum += sun_in(q) * dust * (0.45 + 0.55 * smoothstep(0.0, 14.0, q.y)) * smoothstep(26.0, 19.0, q.y);
		t += gap;
	}
	float much = 1.0 - exp(-sum * gap * thick);
	much = min(much * (0.75 + 0.9 * pow(max(dot(look, sun_to), 0.0), 3.0)), 0.55);
	ALBEDO = sun_light * vec3(1.0, 0.97, 0.88) * floor(much * 28.0 + 0.5) / 28.0;
}
