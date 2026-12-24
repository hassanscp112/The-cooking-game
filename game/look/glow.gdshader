// Light caught in the damp air around a flame.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
uniform vec3 colour : source_color = vec3(1.0, 0.45, 0.12);
uniform float power = 0.10;

void vertex() {
	vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	v.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = colour * r * r * r * power;
}
