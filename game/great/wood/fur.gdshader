// The horse and its saddle in the forest's light: the same painted picture as in the game (travelers/traveler.gdshader), lit as a trunk is.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
#include "res://great/floor/light.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
varying vec3 at;
varying float gate;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(paint, UV).rgb * COLOR.r * (FRONT_FACING ? 1.0 : 0.34);
	c = by_dark(c * 0.55);                                     // the forest's light is stronger than the camp's
	gate = under_crowns(at, CAMERA_POSITION_WORLD);
	ALBEDO = c;
	EMISSION = c * from_sky(mat3(INV_VIEW_MATRIX) * NORMAL, sky_at(at));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * leaked(ATTENUATION, gate) * wood_sun;
}
