// Spilled soup on the table: a wet spot with a ragged edge that dries from the rim inwards.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
#include "res://liquid/wet.gdshaderinc"
varying vec3 tint;
varying float wet;
varying vec3 at;
varying float seed;

void vertex() {
	tint = COLOR.rgb * COLOR.rgb * (0.6 + 0.4 * COLOR.rgb);
	wet = COLOR.a;
	seed = float(INSTANCE_ID) * 0.37;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float g = texture(grit, UV * 0.55 + seed).b;
	float r = length(p) + (g - 0.5) * 0.42;
	float edge = mix(0.35, 0.80, wet);
	float in_it = 1.0 - smoothstep(edge - 0.05, edge, r);
	float lip = smoothstep(edge - 0.30, edge - 0.04, r) * in_it;
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(vec3(p.x * lip * 1.3, 1.0, p.y * lip * 1.3));
	vec4 m = mirror(n, v, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = tint * mix(0.7, 0.42, lip);
	EMISSION = lamp * (m.x * 0.5 + m.y * 0.07 + m.z * 0.10) * smoothstep(0.3, 0.8, wet);
	ALPHA = in_it * mix(0.35, 0.92, wet);
}
