// What shows through the gaps of the roof.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "light.gdshaderinc"
void vertex() {
	POSITION = vec4(VERTEX.xy, -0.99999, 1.0);
}
void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 way = normalize(mat3(INV_VIEW_MATRIX) * v.xyz);
	float s = max(dot(way, wood_sun_to), 0.0);
	vec3 low = wood_air + wood_glow * pow(s, 3.0);
	ALBEDO = shown(mix(low, max(wood_up * vec3(0.55, 0.64, 0.66), low), smoothstep(0.02, 0.5, way.y)) + wood_sun * 0.25 * pow(s, 300.0));
}
