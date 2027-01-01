// Drops in the air: little round things in the soup's own colour. Drawn after the ink.
shader_type spatial;
render_mode cull_back, specular_disabled, depth_draw_always, shadows_disabled;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying vec3 tint;
varying float clear;

void vertex() {
	clear = 1.0 - smoothstep(0.10, 0.18, max(COLOR.r, max(COLOR.g, COLOR.b)) - min(COLOR.r, min(COLOR.g, COLOR.b)));
	tint = COLOR.rgb * COLOR.rgb * (0.6 + 0.4 * COLOR.rgb) * vec3(1.0, 0.95, 0.88);      // as in stream.gdshader
	tint = calm_colour(tint, clear);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(n_);
	float face = clamp(dot(n, v), 0.0, 1.0);
	vec4 m = mirror(n, v, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = tint * (1.0 + 0.3 * face);
	EMISSION = lamp * (m.x * 0.5 + m.y * 0.10) + tint * 0.07;
	ALPHA = mix(1.0, clamp(0.30 + 0.45 * (1.0 - smoothstep(0.2, 0.75, face)) + m.x, 0.0, 1.0), clear);      // of water only the rim and the light in it can be seen
}

void light() {
	vec3 lamp_is = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.42, 0.50, 0.08))), 0.42 * (1.0 - clear));
	DIFFUSE_LIGHT += lamp_is * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.65 + 0.35, 0.0, 1.0) / PI;
}
