// Light standing in the air between the trees: from the eye into the picture in a few steps, asking at each one whether the sun gets there
// (look/sun.gd). Which steps is shuffled from dot to dot, like the colour steps of the whole picture.
shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D sun_map : filter_nearest, repeat_disable, hint_default_black;
uniform mat4 sun_a;
uniform mat4 sun_b;
uniform vec4 sun_cells = vec4(0.0);
uniform float sun_mix = 0.0;
uniform vec3 sun_to = vec3(0.0, 1.0, 0.0);
uniform vec3 beams = vec3(0.0);
const int STEPS = 10;
const float FAR = 21.0;
const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float sees(mat4 into, vec2 cell, vec3 at) {
	vec3 q = (into * vec4(at, 1.0)).xyz;
	vec2 off = abs(q.xy - 0.5);
	vec2 p = clamp(vec2(q.x, 1.0 - q.y), 0.012, 0.988);
	vec4 e = vec4(0.008, 0.005, -0.006, 0.009);              // only a gap a hand's length wide makes a beam one can see
	float a = textureLod(sun_map, (cell + p + e.xy) * 0.25, 0.0).r;
	float b = textureLod(sun_map, (cell + p + e.zw) * 0.25, 0.0).r;
	return step(max(a, b), q.z) * step(max(off.x, off.y), 0.5);
}

void fragment() {
	float z = textureLod(scene_depth, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	v.xyz = v.xyz / v.w - EYE_OFFSET;
	float far = min(length(v.xyz), FAR);
	vec3 way = mat3(INV_VIEW_MATRIX) * normalize(v.xyz);
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float shuffle = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	float sum = 0.0;
	for (int i = 0; i < STEPS; i++) {
		float t = far * (float(i) + shuffle) / float(STEPS);
		vec3 at = CAMERA_POSITION_WORLD + way * t;
		bool later = i % 2 == 1;                                // the earlier and the later picture take turns
		float lit = later ? sees(sun_b, sun_cells.zw, at) * sun_mix : sees(sun_a, sun_cells.xy, at) * (1.0 - sun_mix);
		sum += 2.0 * lit * exp(-max(at.y, 0.0) * 0.16);
	}
	sum *= far / float(STEPS);
	float towards = 0.35 + 1.9 * pow(max(dot(way, sun_to), 0.0), 3.0);
	ALBEDO = beams * towards * (1.0 - exp(-max(sum - 0.35, 0.0) * 0.17));
}
