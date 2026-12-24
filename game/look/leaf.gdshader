// Boughs, ferns, low bushes and fallen leaves: cards with holes, lit from both sides, moving a little in the night air.
// The corner colour says how dark a spot is (r), how much it sways (g) and what the camp fire sees (a).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;

#include "evening.gdshaderinc"
uniform sampler2D tile_a : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.03;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y += sin(TIME * 0.9 + at.x * 1.3 + at.z * 0.7) * sway * COLOR.g;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(tile_a, UV);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 col = c.rgb * tint;
	ALBEDO = col * COLOR.r;
	EMISSION = col * (COLOR.r * from_sky(vec3(0.0, 0.4, 0.0)) + mix(0.3, 1.0, COLOR.r) * from_fire(at, vec3(0.0), COLOR.a, 1.0));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}
