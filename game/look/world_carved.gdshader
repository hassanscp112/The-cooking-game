// look/world.gdshader with something cut into it. A shader of its own, so that the thousand things without a label don't pay for it.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/carved.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec3 band : source_color = vec3(1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float glow = 0.0;

void vertex() {
	carved_p = carved_at(VERTEX);
	carved_n = carved_side(NORMAL);
}

void fragment() {
	vec4 c = texture(paint, UV);
	c.rgb = mix(c.rgb * band, c.rgb, c.a) * tint;
	ALBEDO = carve(c.rgb, carved_p, carved_n);
	EMISSION = c.rgb * glow;
}
