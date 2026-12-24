// The bubbles on a boiling pot: a thin skin of soup with air in it. You see the soup through it, a darker edge and one small light.
shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_never, unshaded, shadows_disabled, fog_disabled;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying flat vec4 tint;

void vertex() {
	tint = vec4(COLOR.rgb * COLOR.rgb * (0.6 + 0.4 * COLOR.rgb), COLOR.a);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(n_);
	float face = clamp(dot(n, v), 0.0, 1.0);
	float rim = 1.0 - smoothstep(0.10, 0.75, face);
	float light = mirror(n, v, 1.0).x;
	ALBEDO = mix(tint.rgb * mix(1.15, 0.42, rim), lamp, light * 0.75);
	ALPHA = clamp(0.16 + rim * 0.50 + light * 0.7, 0.0, 0.9) * mix(0.2, 1.0, tint.a);
}
