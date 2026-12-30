// Steam over bread that has just come out. INSTANCE_CUSTOM: x its own number, y how much
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://look/evening.gdshaderinc"
uniform sampler2D grit : filter_linear, repeat_enable;
varying float life;
varying float own;
varying float much;
varying vec3 light;

void vertex() {
	own = INSTANCE_CUSTOM.x;
	life = fract(TIME * (0.16 + 0.05 * own) + own * 7.3);
	vec3 w = MODEL_MATRIX[3].xyz + vec3(sin(life * 5.0 + own * 20.0) * 0.05, life * 0.55, cos(life * 4.0 + own * 13.0) * 0.04 * life);
	light = from_sky(vec3(0.0, 1.0, 0.0)) + sun_light * 0.25;
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	much = INSTANCE_CUSTOM.y * smoothstep(0.0, 0.2, life) * smoothstep(1.0, 0.35, life) * smoothstep(0.35, 0.9, length(v.xyz)) * smoothstep(11.0, 7.0, length(v.xyz));
	v.xy += VERTEX.xy * vec2(0.16, 0.30) * (0.6 + life);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 q = (floor(UV * vec2(12.0, 22.0)) + 0.5) / vec2(12.0, 22.0);
	float torn = texture(grit, q * vec2(0.20, 0.13) + vec2(own * 5.0, own * 3.0 + TIME * 0.05)).g;
	float a = clamp((1.0 - length((q - 0.5) * 2.0)) * 1.7 - (0.50 - torn) * 2.0, 0.0, 1.0);
	ALBEDO = vec3(0.86, 0.84, 0.80) * light;
	ALPHA = floor(a * 4.0 + 0.5) / 4.0 * much * 0.34;
}
