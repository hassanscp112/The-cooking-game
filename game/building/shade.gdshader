// The dimness a house lays on the ground in it and close round it. COLOR.r: how much light is left
shader_type spatial;
render_mode unshaded, blend_mul, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never;
#include "res://great/planet.gdshaderinc"

void vertex() {
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
	ALBEDO = vec3(COLOR.r);
}
