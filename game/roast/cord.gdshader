// The cord a roast hangs on: two strands that wind round each other when it turns, and come apart again.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
uniform sampler2D tile_a : source_color, filter_nearest_mipmap, repeat_enable;
uniform float twist = 6.0;               // radians from top to bottom
varying vec3 at;

void vertex() {
	float a = VERTEX.y * twist;
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xz = r * VERTEX.xz;
	NORMAL.xz = r * NORMAL.xz;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 c = texture(tile_a, UV).rgb;
	ALBEDO = c;
	EMISSION = c * (from_sky(face) + from_fire(at, face, 0.7, 0.35));
}
