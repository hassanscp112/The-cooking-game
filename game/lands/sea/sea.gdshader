// The sea, see-through where it is shallow. No ink lines on it: whatever stands under it gets them.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "sheet.gdshaderinc"

void fragment() {
	vec4 c = water((CAMERA_POSITION_WORLD - land_at));
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
