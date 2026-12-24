// Everything in the kitchen: plain painted colour with big visible texels and soft daylight falloff.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec3 band : source_color = vec3(1.0);   // painted where the picture is see-through (sleeve bands)
uniform vec3 tint : source_color = vec3(1.0);
uniform float glow = 0.0;
uniform float wrap_light = 0.0;

void fragment() {
	vec4 c = texture(paint, UV);
	ALBEDO = mix(c.rgb * band, c.rgb, c.a) * tint;
	EMISSION = c.rgb * tint * glow;
}
