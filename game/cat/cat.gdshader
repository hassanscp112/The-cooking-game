// A cat's fur: a painted picture with big dots. Vertex colour r: how dark it is there, in the folds and in the hollow of the ears.
// Only the outside is drawn. Where a cat curls up the skin folds over itself, and its inside would show as a dark slit.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;

void fragment() {
	ALBEDO = texture(paint, UV).rgb * COLOR.r;
}
