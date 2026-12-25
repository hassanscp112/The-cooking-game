// Thin mist that lies on the pond in the morning and a little in the evening: two flat sheets of torn wisps that drift apart.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

#include "evening.gdshaderinc"
uniform sampler2D map : filter_linear, repeat_disable;       // the pond's depth, see look/pond.gdshader
uniform vec4 map_at;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform float way = 1.0;                                     // the upper sheet drifts otherwise than the lower one
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	float d = distance(at, CAMERA_POSITION_WORLD);
	vec2 q = p * vec2(0.030, 0.046) + vec2(TIME * 0.0032 * way, TIME * 0.0011) + way * 0.37;
	float n = textureLod(grit, q, 3.4).g * 0.62 + textureLod(grit, q * 2.7 - vec2(TIME * 0.0024 * way, 0.0), 2.6).g * 0.38;
	float wisp = smoothstep(0.205, 0.315, n);
	float over = smoothstep(0.02, 0.30, texture(map, (p - map_at.xy) / map_at.zw).r);      // it thins out towards the shore
	vec3 to = (at - CAMERA_POSITION_WORLD) / d;
	ALBEDO = min(air * 1.12 + 0.02 + air_glow * (0.25 + 0.75 * pow(max(dot(to, sun_to), 0.0), 3.0)), vec3(1.0));
	ALPHA = floor(wisp * over * smoothstep(0.08, 0.50, haze.w) * smoothstep(1.0, 5.0, d) * 0.62 * 16.0 + 0.5) / 16.0;
}
