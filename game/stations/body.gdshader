// The stations' own wood, bark, clay and straw: like look/world.gdshader, and where the picture is see-through a lantern burns.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/carved.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform float glow = 0.0;                // 0 the lantern is out, 1 it burns

void vertex() {
	carved_p = carved_at(VERTEX);
	carved_n = carved_side(NORMAL);
}

void fragment() {
	vec4 c = texture(paint, UV);
	float pane = step(c.a, 0.5);
	float breath = 0.95 + 0.05 * sin(TIME * 6.1 + sin(TIME * 2.3) * 3.0);
	ALBEDO = carve(c.rgb, carved_p, carved_n) * mix(1.0, 0.45, pane);
	EMISSION = c.rgb * (pane * glow * breath * 1.2);
}
