// Grass and ripe wheat: like leaf.gdshader, but drawn after the ink lines (render_priority in sunny.gd), so that a field of them is no net of black lines.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_always;

#include "res://lands/sunny/leaf.gdshaderinc"

void fragment() {
	ALBEDO = leaf(UV, COLOR, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = 1.0;
}
