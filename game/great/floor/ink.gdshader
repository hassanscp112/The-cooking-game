shader_type spatial;
// look/ink.gdshader for the great wood: thinner, and no lines on what lies under water.
// The ink lines, taken over from Scrapshift's look kit (outline_phone.gdshader) and made to run in both of Godot's phone renderers.
// Everything is worked out of the depth picture: along a flat surface 1 / depth changes by the same step from pixel to pixel,
// so a step to the left that isn't the step to the right is an edge, and how sharply the slope turns is a crease.
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
#include "light.gdshaderinc"
uniform sampler2D high_map : filter_linear, repeat_disable;
uniform vec3 ink_color : source_color = vec3(0.012, 0.010, 0.010);
uniform float strength = 0.55;
uniform float normal_strength = 0.20;
uniform vec2 depth_edge_range = vec2(0.018, 0.055);
uniform vec2 normal_edge_range = vec2(0.42, 0.80);      // a round thing's flat faces are no lines, only a sharper turn is
uniform float fade_start = 10.0;                          // the ink dies out before the fog is full
uniform float fade_end = 20.0;
uniform float crease_fade_start = 4.5;
uniform float crease_fade_end = 9.0;
uniform float broad = 1.0;                               // a line is so many dots thick: two where two fine dots make one of the picture

float view_depth(float d, vec4 k) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	return -(k.x * d + k.y) / (k.z * d + k.w);
}

vec3 normal_of(float inv, float step_x, float step_y, vec2 ray, vec2 px) {
	vec2 g = vec2(step_x / px.x, step_y / px.y);
	return normalize(vec3(-g, inv - dot(g, ray)));
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec4 k = vec4(INV_PROJECTION_MATRIX[2][2], INV_PROJECTION_MATRIX[3][2], INV_PROJECTION_MATRIX[2][3], INV_PROJECTION_MATRIX[3][3]);
	vec2 px = broad / VIEWPORT_SIZE;
	float center = view_depth(textureLod(scene_depth, uv, 0.0).r, k);
	vec4 around = vec4(
			view_depth(textureLod(scene_depth, uv - vec2(px.x, 0.0), 0.0).r, k),
			view_depth(textureLod(scene_depth, uv + vec2(px.x, 0.0), 0.0).r, k),
			view_depth(textureLod(scene_depth, uv - vec2(0.0, px.y), 0.0).r, k),
			view_depth(textureLod(scene_depth, uv + vec2(0.0, px.y), 0.0).r, k));
	vec2 ray = vec2((uv.x * 2.0 - 1.0) * INV_PROJECTION_MATRIX[0][0], (uv.y * 2.0 - 1.0) * INV_PROJECTION_MATRIX[1][1])
			+ INV_PROJECTION_MATRIX[3].xy - EYE_OFFSET.xy * INV_PROJECTION_MATRIX[3].w;      // an eye in a headset looks past the middle of its picture; on a screen this is 0
	float dist = center * length(vec3(ray, 1.0));
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);
	float crease_fade = 1.0 - smoothstep(crease_fade_start, crease_fade_end, dist);

	float inv = 1.0 / max(center, 0.001);
	vec4 inv_around = 1.0 / max(around, vec4(0.001));
	float left = inv - inv_around.x;
	float right = inv_around.y - inv;
	float up = inv - inv_around.z;
	float down = inv_around.w - inv;
	// an edge: a neighbour lies further back than this very surface would reach there. The slope is the flatter side's own,
	// so a board seen along its face has no scratches.
	vec2 flat_step = vec2(abs(left) < abs(right) ? left : right, abs(up) < abs(down) ? up : down);
	vec4 goes_to = 1.0 / max(vec4(inv - flat_step.x, inv + flat_step.x, inv - flat_step.y, inv + flat_step.y), vec4(0.02));
	vec4 back = min(around - vec4(center), around - goes_to);
	float step_back = max(0.0, max(max(back.x, back.y), max(back.z, back.w)));

	vec2 ray_px = vec2(2.0 * px.x * INV_PROJECTION_MATRIX[0][0], 2.0 * px.y * INV_PROJECTION_MATRIX[1][1]);
	vec3 na = normal_of(inv, left, up, ray, ray_px);
	vec3 nb = normal_of(inv, right, down, ray, ray_px);
	vec3 normal = normal_of(inv, flat_step.x, flat_step.y, ray, ray_px);
	float graze = 1.0 / max(abs(normal.z), 0.12);
	float same_face = max(0.12, center * 0.018);
	vec4 apart = abs(around - vec4(center));
	float whole = step(max(max(apart.x, apart.y), max(apart.z, apart.w)), same_face * graze);

	float depth_edge = smoothstep(depth_edge_range.x * graze, depth_edge_range.y * graze, step_back / max(center, 1.0));
	float normal_edge = smoothstep(normal_edge_range.x, normal_edge_range.y, length(na - nb)) * whole;
	vec2 rim = step(px * 1.01, uv) * step(uv, 1.0 - px * 1.01);      // no neighbours beyond the picture
	vec3 place = (INV_VIEW_MATRIX * vec4(vec3(ray.x, ray.y, -1.0) * center, 1.0)).xyz;
	vec2 bed = max(abs(place.x), abs(place.z)) < 31.5 ? textureLod(high_map, place.xz / 64.0 + 0.5, 0.0).rg : vec2(0.0, 1.0);
	float drowned = step(bed.g, 0.0) * step(place.y, bed.r - bed.g + 0.02);
	// a pen that is lifted now and then, and paler the more air lies between
	float pen = smoothstep(0.38, 0.60, textureLod(gaps, place.xz * 0.11 + place.y * 0.23, 0.0).g + 0.10 * textureLod(gaps, place.xz * 0.9, 0.0).g - 0.02);
	float clear = 1.0 - air_to(place, CAMERA_POSITION_WORLD).a;
	float pressed = mix(0.12, 1.0, pen) * smoothstep(0.35, 0.95, clear);
	ALBEDO = ink_color;
	ALPHA = max(fade * depth_edge * strength, crease_fade * normal_edge * normal_strength) * rim.x * rim.y * pressed * (1.0 - drowned) * mix(1.0, 0.25, smoothstep(2.6, 4.5, place.y));      // and the roof is no lace of lines
}
