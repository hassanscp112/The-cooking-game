// Light standing in the mist: from the eye into the picture in steps, asking at each whether the sun gets there through the roof.
shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
#include "light.gdshaderinc"
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
uniform float strong = 0.0;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}
void fragment() {
	if (strong <= 0.001) {
		discard;
	}
	float z = textureLod(depths, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	v.xyz /= v.w;
	float far = min(length(v.xyz), 34.0);
	vec3 way = mat3(INV_VIEW_MATRIX) * normalize(v.xyz);
	float shuffle = noise_dot(FRAGCOORD.xy);
	float sum = 0.0;
	float foot = bed_at(CAMERA_POSITION_WORLD.xz).r;
	for (int i = 0; i < 20; i++) {
		float t = far * (float(i) + shuffle) / 20.0;
		vec3 p = CAMERA_POSITION_WORLD + way * t;
		sum += sun_through(p) * exp(-max(p.y - foot, 0.0) * 0.10) * exp(-t * 0.035);
	}
	sum *= far / 20.0;
	float towards = 0.25 + 1.6 * pow(max(dot(way, wood_sun_to), 0.0), 3.0);
	ALBEDO = wood_sun * strong * towards * (1.0 - exp(-max(sum - 0.15, 0.0) * 0.10));
}
