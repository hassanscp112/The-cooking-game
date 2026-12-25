// Flour on wood: thick in the middle, single grains and streaks where it gets thin
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, depth_draw_never;
#include "res://dough/dough.gdshaderinc"

uniform sampler2D lies : filter_linear, repeat_disable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;

void fragment() {
	float much = texture(lies, UV).r;
	float g = texture(grit, UV * vec2(7.0, 3.5)).r * 0.6 + texture(grit, UV * vec2(23.0, 11.5) + 0.3).r * 0.4;
	g = clamp((g - 0.19) / 0.17, 0.0, 1.0);
	float a = smoothstep(g * 0.9, g * 0.9 + 0.22, much * 1.12);
	if (a < 0.04) {
		discard;
	}
	ALBEDO = FLOUR * (0.90 + 0.15 * g);
	ALPHA = a * 0.88;
}
