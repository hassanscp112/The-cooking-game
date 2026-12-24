// Drops in the air, and the bubbles on a boiling pot: little round things in the soup's own colour. Drawn after the ink.
shader_type spatial;
render_mode cull_back, specular_disabled, depth_draw_always, shadows_disabled;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
uniform float skin = 0.0;            // 1: a bubble, only a skin with air in it
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying vec3 tint;

void vertex() {
	tint = COLOR.rgb * COLOR.rgb * (0.6 + 0.4 * COLOR.rgb);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(n_);
	float face = clamp(dot(n, v), 0.0, 1.0);
	vec4 m = mirror(n, v, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float rim = (1.0 - smoothstep(0.22, 0.62, face)) * COLOR.a;      // the smallest ones have none, they would be black dots
	ALBEDO = tint * mix(1.0 + 0.3 * face, 1.12 - 0.72 * rim, skin);
	EMISSION = lamp * (m.x * mix(0.5, 0.42, skin) + m.y * 0.10) + tint * mix(0.14, 0.04, skin);
	ALPHA = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.65 + 0.35, 0.0, 1.0) / PI;
}
