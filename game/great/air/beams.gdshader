// Light standing in the mist: from the eye into the picture in steps, asking at each whether the sun gets there.
// Two by two fine dots make one of the picture, so each of them takes its own few steps and together they are many.
shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
#include "light.gdshaderinc"
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
uniform float strong = 0.0;
uniform float thin = 0.0;                                     // what hangs in the air everywhere on a clear morning, not only in the hollows
uniform int steps = 6;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}
void fragment() {
	float z = textureLod(depths, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	v.xyz /= v.w;
	float far = min(length(v.xyz), 42.0);
	vec3 way = mat3(INV_VIEW_MATRIX) * normalize(v.xyz);
	ivec2 dot_ = ivec2(FRAGCOORD.xy);
	float shuffle = (noise_dot(floor(FRAGCOORD.xy * 0.5)) + float((dot_.x & 1) + 2 * (dot_.y & 1))) * 0.25;
	float s = max(dot(way, wood_sun_to), 0.0);
	int n = steps + int(float(steps) * 1.7 * smoothstep(0.93, 0.985, s));      // round the sun they are bright, and few steps would show as a pattern of dots
	float sum = 0.0;
	for (int i = 0; i < n; i++) {
		float t = (float(i) + shuffle) / float(n);
		t = t * t * far;                                          // closer steps near the eye
		vec3 p = CAMERA_POSITION_WORLD + way * t;
		float over = p.y - mist_top(p.xz);
		float thick = wood_mist.x / (1.0 + exp(clamp(over / wood_mist.w, -30.0, 30.0))) + thin;
		if (thick > 0.0005) {
			sum += sun_through(p) * clouded(p) * thick * exp(-t * (0.012 + wood_mist.x * 0.5)) * 2.0 * sqrt(t / max(far, 0.01));      // and as wide as the step is
		}
	}
	sum *= far / float(n);
	float towards = (0.16 + 1.5 * s * s * s) * (1.0 - 0.8 * smoothstep(0.984, 0.998, s));      // the beams fade before they meet in the sun: never a star there, never a cross
	ALBEDO = wood_sun * strong * towards * sum * 0.52;
}
