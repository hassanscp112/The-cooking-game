// The painted distance: a big round picture around the clearing.
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform sampler2D paint : source_color, filter_nearest, repeat_enable;
uniform vec3 night : source_color = vec3(0.13, 0.17, 0.24);

void fragment() {
	vec3 c = texture(paint, vec2(UV.x, UV.y * 2.0)).rgb;
	ALBEDO = dot(c, vec3(0.3, 0.59, 0.11)) * night;      // only the shapes of the painted evening are left
}
