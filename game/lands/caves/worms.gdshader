// Glow-worms under the roof of a dark hall (they live in caves of New Zealand): each a block of whole dots of the picture, so that none comes out as a star with arms.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec3 land_at = vec3(0.0);
mat4 homely(mat4 m) {
	m[3].xyz -= land_at;
	return m;
}
uniform float level = -1e6;
uniform vec3 colour = vec3(0.26, 0.90, 0.80);
uniform float much = 1.0;
varying flat float bright;

void vertex() {
	vec3 at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	vec4 p = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + land_at + normalize((CAMERA_POSITION_WORLD - land_at) - at) * 0.10, 1.0);
	vec2 half_ = VIEWPORT_SIZE * 0.5;
	vec2 dot_ = floor((p.xy / p.w) * half_) / half_;
	float far = distance(at, (CAMERA_POSITION_WORLD - land_at));
	float size = far < 26.0 ? 2.0 : 1.0;
	float luck = UV2.x;
	p.xy = (dot_ + (UV * size) / half_) * p.w;
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		p = vec4(2.0, 2.0, 2.0, 1.0);
	}
	POSITION = p;
	bright = (0.35 + 0.65 * luck * luck) * (0.82 + 0.18 * sin(TIME * (0.4 + luck) + luck * 60.0)) * smoothstep(75.0, 20.0, far) * much;
}

void fragment() {
	ALBEDO = colour * bright;
}
