shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;   // no depth, so no ink around every blade
uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform vec3 light : source_color = vec3(0.62, 0.42, 0.26);
varying float lit;

void vertex() {
	float k = float(INSTANCE_ID % 3);
	UV.x = (UV.x + k) / 3.0;
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	lit = 0.06 + exp(-max(length(w.xz * vec2(0.8, 1.0)) - 2.2, 0.0) * 0.75);     // only as far as the lanterns reach
	VERTEX.x += sin(TIME * 1.1 + w.x * 1.7 + w.z) * 0.05 * (1.0 - UV.y);
}

void fragment() {
	vec4 c = texture(paint, UV);
	ALBEDO = c.rgb * light * lit;
	ALPHA = step(0.5, c.a);
}
