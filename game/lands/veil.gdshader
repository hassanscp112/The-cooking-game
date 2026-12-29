// Thin things made of water: clouds that lie on a wall, the spray under a waterfall, morning mist. A torn sheet that always faces the eye.
// Lucky numbers: which piece of the noise (x), how thick (y), 1: it is spray and shows a bow where the light stands right (z).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "light.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float thick = 0.8;
uniform float moves = 0.004;
uniform float level = -1e6;
varying vec3 at;
varying flat vec4 mine;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - mid;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x));
	at = mid + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	mine = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = dot(q, q);
	vec3 eye = CAMERA_POSITION_WORLD;
	float far = distance(at, eye);
	float t = TIME * moves;
	float n = textureLod(drifting, UV * vec2(0.42, 0.26) + mine.x * 7.0 + vec2(t, 0.0), 0.0).r * 0.62
			+ textureLod(drifting, UV * vec2(1.1, 0.8) + mine.x * 13.0 + vec2(t * 1.7, t * 0.8), 0.0).r * 0.28
			+ textureLod(drifting, UV * vec2(2.9, 2.3) + mine.x * 5.0 + vec2(-t * 2.0, t), 0.0).r * 0.10;
	float a = smoothstep(0.0, 0.30, (1.0 - r) * 0.42 + n - 0.62) * mine.y * thick;
	a = floor(a * 7.0 + 0.5) / 7.0;
	float z = textureLod(scene_depth, SCREEN_UV, 0.0).r;      // it thins out where it meets a wall or a tree, it is not cut off there
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(0.0, 0.0, z, 1.0);
	a *= smoothstep(0.0, mix(80.0, 9.0, mine.z), VERTEX.z - v.z / v.w);
	a *= smoothstep(1.0, 0.72, r) * smoothstep(1.0, 12.0, far);
	if (a < 0.02 || (eye.y < level && at.y < level)) {
		discard;
	}
	vec3 look = (at - eye) / far;
	float to_sun = max(dot(look, sun_to), 0.0);
	float free = sun_free(at, 30.0 * (1.0 - mine.z) + 2.0);
	vec3 col = sky_up * 0.82 + sun_light * free * (0.20 + 0.28 * (n - 0.4) * 2.0 * clamp(q.y * -0.5 + 0.6, 0.0, 1.0) + 0.5 * pow(to_sun, 6.0));
	col = min(col, vec3(0.92));
	if (mine.z > 0.5) {
		float bow = degrees(acos(clamp(-dot(look, sun_to), -1.0, 1.0)));       // 42 degrees round the shade of one's own head: where a bow really stands
		float k = (bow - 40.2) / 2.6;
		if (k > 0.0 && k < 1.0) {
			vec3 hue = clamp(vec3(k * 2.4 - 1.0, 1.0 - abs(k * 2.4 - 1.15), 1.3 - k * 2.6), 0.0, 1.0);
			col += hue * sun_light * free * 0.42;
			a = max(a, 0.22 * smoothstep(1.0, 0.7, r) * free);
		}
	}
	ALBEDO = through_air(col, at, eye);
	ALPHA = a;
}
