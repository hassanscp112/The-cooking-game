// The same as look/world.gdshader, for many at once, each in its own colour.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;

void fragment() {
	ALBEDO = texture(paint, UV).rgb * COLOR.rgb;
}
