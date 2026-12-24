shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;   // no depth, so no ink around every blade
uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform vec3 light : source_color = vec3(0.86, 0.80, 0.76);

void vertex() {
	float k = float(INSTANCE_ID % 3);
	UV.x = (UV.x + k) / 3.0;
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.1 + w.x * 1.7 + w.z) * 0.05 * (1.0 - UV.y);
}

void fragment() {
	vec4 c = texture(paint, UV);
	ALBEDO = c.rgb * light;
	ALPHA = step(0.5, c.a);
}
