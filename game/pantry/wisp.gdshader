// The thread of steam from the tasting spoon up to its pictures, in the same dots.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform float gone = 0.0;
uniform float t = 0.0;
uniform vec2 field = vec2(36.0, 30.0);

void vertex() {
	mat4 m = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	vec2 d = floor(vec2((UV.x - 0.5) * field.x, (1.0 - UV.y) * field.y));
	float high = d.y / (field.y - 14.0);
	float bend = sin(d.y * 0.42 - t * 3.4) * (0.6 + 2.6 * high) + sin(d.y * 0.23 - t * 2.1 + 1.0) * 1.4 * high;
	float wide = 1.2 + 3.4 * high * high;
	float wisp = (1.0 - smoothstep(0.2, 1.0, abs(d.x + 0.5 - bend) / wide)) * (1.0 - smoothstep(0.75, 1.35, high)) * smoothstep(0.0, 0.10, high);
	ALBEDO = vec3(0.80, 0.78, 0.74);
	ALPHA = wisp * (1.0 - gone) * smoothstep(0.0, 0.3, t) * (0.34 + 0.24 * sin(d.y * 0.8 - t * 5.0));
}
