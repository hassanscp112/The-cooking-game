// Spilled soup on the table: a wet spot with a ragged edge that dries from the rim inwards.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
#include "res://liquid/wet.gdshaderinc"
uniform float size = 1.0;                                  // how much of its square it fills: a puddle on the ground grows
uniform vec4 own = vec4(0.0);                               // its colour and how wet it is, where no instance says it
varying vec3 tint;
varying float wet;
varying vec3 at;
varying float seed;
varying float clear;                                        // water: wood is darker where it is wet, and it shines

void vertex() {
	vec4 c = own.a > 0.0 ? own : COLOR;
	tint = c.rgb * (0.35 + 0.65 * c.rgb) * vec3(1.12, 0.92, 0.74);
	wet = c.a;
	clear = 1.0 - smoothstep(0.10, 0.18, max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)));
	seed = float(INSTANCE_ID) * 0.37;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) / size;
	float g = texture(grit, (size > 0.999 ? UV * 0.55 : at.xz * 1.6) + seed).b;
	float r = length(p) + (g - 0.5) * 0.42;
	float edge = mix(0.35, 0.76, wet);                       // never as far as the edge of its square
	float in_it = 1.0 - smoothstep(edge - 0.05, edge, r);
	float lip = smoothstep(edge - 0.30, edge - 0.04, r) * in_it;
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(vec3(p.x * lip * 1.3, 1.0, p.y * lip * 1.3));
	vec4 m = mirror(n, v, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(tint * mix(0.7, 0.42, lip), vec3(0.045, 0.040, 0.036), clear);
	EMISSION = tint * lamp * 0.16 * wet * (1.0 - clear) + lamp * (m.x * 0.5 + m.y * 0.07 + m.z * 0.10) * smoothstep(0.3, 0.8, wet);
	ALPHA = in_it * mix(mix(0.35, 0.92, wet), 0.20 + 0.25 * wet + 0.15 * lip + 0.3 * m.x, clear);
}
