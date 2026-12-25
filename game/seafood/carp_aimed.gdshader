// the light on the carp you aim at, see look/aimed.gdshader. It folds open and puffs up with it
shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;
#include "res://seafood/fold.gdshaderinc"
uniform sampler2D inner : source_color, filter_nearest, repeat_disable;
uniform float slit = 0.0;
uniform float flat_ = 0.0;
uniform float curl = 0.0;

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	vec2 at;
	unfold(p, n, COLOR, slit, flat_, curl);
	puffed(p, UV, smoothstep(0.9, 1.25, slit), at);
	curled(p, n, curl);
	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	ALBEDO = UV.x > 1.0 ? texture(inner, UV - vec2(1.0, 0.0)).rgb * vec3(0.16, 0.12, 0.08) : vec3(0.05, 0.035, 0.015);
}
