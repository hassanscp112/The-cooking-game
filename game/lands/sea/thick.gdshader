// A dark, cold sea: one does not look into it, so it is drawn like land. Its crests get ink lines, and what lies under it is hidden. Where it gets thin over the ground it ends in dots.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "sheet.gdshaderinc"

void fragment() {
	vec4 c = water((CAMERA_POSITION_WORLD - land_at));
	vec2 q = floor(FRAGCOORD.xy);
	float dots = fract(q.x * 0.5 + q.y * 0.75 - 0.25 * step(0.5, fract(q.y * 0.5)));
	if (c.a < 0.28 + 0.05 * dots) {
		discard;
	}
	ALBEDO = c.rgb;
}
