// What you aim at catches light in its own colours, so a copper pot stays copper.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;

uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float more = 0.34;

void fragment() {
	ALBEDO = (texture(paint, UV).rgb * vec3(1.0, 0.88, 0.70) + 0.03) * tint * more;
}
