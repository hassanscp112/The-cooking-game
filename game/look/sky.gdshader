// The painted distance: a big round picture around the clearing.
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform sampler2D paint : source_color, filter_nearest, repeat_enable;

void fragment() {
	ALBEDO = texture(paint, vec2(UV.x, UV.y * 2.0)).rgb;
}
