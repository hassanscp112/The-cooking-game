// Dark outlines. On any flat surface the depth buffer changes in a straight line across the screen,
// so wherever it bends there is an edge. That needs five looks at the depth picture and nothing else.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color = vec3(0.085, 0.045, 0.04);
uniform float strength = 0.9;
uniform float fade_near = 3.0;
uniform float fade_far = 9.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float dist(vec2 uv, mat4 inv) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inv * vec4(0.0, 0.0, d * 2.0 - 1.0, 1.0);
#else
	vec4 v = inv * vec4(0.0, 0.0, d, 1.0);
#endif
	return -v.w / v.z;                       // one over the distance: this is what stays straight on flat things
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	mat4 inv = INV_PROJECTION_MATRIX;
	float c = dist(SCREEN_UV, inv);
	float l = dist(SCREEN_UV - vec2(px.x, 0.0), inv);
	float r = dist(SCREEN_UV + vec2(px.x, 0.0), inv);
	float u = dist(SCREEN_UV - vec2(0.0, px.y), inv);
	float d = dist(SCREEN_UV + vec2(0.0, px.y), inv);
	float foot = px.y * 2.0 * inv[1][1];     // width of one pixel at distance one
	vec2 bend = vec2(l + r - 2.0 * c, u + d - 2.0 * c) / (c * foot);
	// near side of an outline, or a ridge: neighbours fall away
	float ridge = max(-bend.x, -bend.y);
	// inner corner: neighbours come closer, but only a little (a lot means we are behind something)
	float jump = max(max(l, r), max(u, d)) / c - 1.0;
	float groove = max(bend.x, bend.y) * step(jump, 0.035);
	float e = max(smoothstep(0.75, 2.2, ridge), 0.62 * smoothstep(0.85, 2.4, groove));
	vec2 rim = step(px * 1.01, SCREEN_UV) * step(SCREEN_UV, 1.0 - px * 1.01);   // no neighbours beyond the picture
	e *= rim.x * rim.y;
	e *= 1.0 - 0.75 * smoothstep(fade_near, fade_far, 1.0 / c);
	ALBEDO = ink;
	ALPHA = e * strength;
}
