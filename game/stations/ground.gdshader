// What lies on the ground round a station: its shade, spilt flour, chips, ash. Lit like the ground itself, see look/scan.gdshader.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back, depth_draw_never, shadows_disabled;

#include "res://look/evening.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 p = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	p.z += 0.0006 * p.w;                 // a hair nearer than the earth it lies on
	POSITION = p;
}

void fragment() {
	vec4 c = texture(paint, UV);
	vec3 up = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 left = past_people(at);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	EMISSION = c.rgb * (left.x * from_sky(up) + left.y * from_sun(at, up) + left.z * from_fire(at, up, 1.0, 0.0));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
