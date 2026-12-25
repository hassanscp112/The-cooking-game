// A rope: four strands that go round and round.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_enable;

void fragment() {
	ALBEDO = texture(paint, UV).rgb;
}
