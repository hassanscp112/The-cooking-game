// The dimness a house lays on the ground in it and close round it. COLOR.r: how much light is left
shader_type spatial;
render_mode unshaded, blend_mul, fog_disabled, shadows_disabled, cull_disabled, depth_draw_never;
#include "res://great/planet.gdshaderinc"
uniform float done = 1e6;                                      // it grows with the house: a little from the stone foot, the most from the straw

void vertex() {
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
	ALBEDO = vec3(mix(1.0, COLOR.r, 0.3 * smoothstep(40.0, 110.0, done) + 0.7 * smoothstep(200.0, 262.0, done)));
}
