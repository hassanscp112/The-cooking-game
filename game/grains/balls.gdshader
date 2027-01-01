// Chickpeas that lie or roll in a vessel, see balls.gd
shader_type spatial;
render_mode cull_back, specular_disabled, depth_draw_always, shadows_disabled;      // drawn after the ink
#include "res://grains/ball_look.gdshaderinc"

void vertex() {
	ball = VERTEX;
	own = COLOR.rgb;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	ALBEDO = peel(v);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n_), 0.0)).xyz);
	ALPHA = 1.0;
}
