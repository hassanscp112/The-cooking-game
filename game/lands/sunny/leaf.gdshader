// Leaves of the sunny hills: lands/plant.gdshader, and olive leaves turn their pale undersides out when the wind goes through them (silver).
// stalks: grass and wheat, drawn after the ink, so that a whole field of them is no net of black lines.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/sunny/leaf.gdshaderinc"

void fragment() {
	ALBEDO = leaf(UV, COLOR, (CAMERA_POSITION_WORLD - land_at));
}
