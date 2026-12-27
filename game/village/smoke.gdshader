// The village's smoke, one drawing for all chimneys, all of it from the clock. Custom data of each puff: when it was born (r), how much its house burns (g), the bread oven (b).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://look/evening.gdshaderinc"
uniform sampler2D grit : filter_linear, repeat_enable;
uniform float hearths = 1.0;                 // how many cook just now: morning, noon and evening
varying float life;
varying float seen;
varying float own;
varying vec3 light;
varying vec3 at;

void vertex() {
	own = INSTANCE_CUSTOM.r;
	float much = INSTANCE_CUSTOM.g * mix(hearths, 1.0, INSTANCE_CUSTOM.b);
	life = fract(TIME * 0.085 + own);
	vec3 w = MODEL_MATRIX[3].xyz;
	float gust = 0.8 + 0.35 * sin(TIME * 0.21 + w.x * 0.07);
	w.y += 0.05 + life * (7.6 - 1.4 * gust);
	w.x += life * life * 3.4 * gust + sin(life * 8.0 + own * 9.0 + w.z) * 0.22 * life;
	w.z += life * life * 1.1 + cos(life * 6.0 + own * 5.0) * 0.20 * life;
	at = w;
	light = from_sky(vec3(0.0, 1.0, 0.0)) * 1.10 + sun_light * 0.30;
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	seen = clamp(much, 0.0, 1.0) * 0.88 * smoothstep(1.5, 5.0, length(v.xyz));
	v.xy += VERTEX.xy * (0.24 + life * 1.75) * (0.75 + 0.35 * much);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 q = (floor(UV * 20.0) + 0.5) / 20.0;
	float r = 1.0 - length(q - 0.5) * 2.0;
	float torn = texture(grit, q * 0.32 + vec2(own * 7.0, own * 3.0 - TIME * 0.02)).g;
	float a = clamp(r * 1.9 - (0.42 - torn) * 1.1, 0.0, 1.0) * smoothstep(0.0, 0.10, life) * smoothstep(1.0, 0.45, life);
	ALBEDO = vec3(0.80, 0.79, 0.76) * light * (0.78 + 0.5 * torn);
	ALPHA = floor(a * 5.0 + 0.5) / 5.0 * seen;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
