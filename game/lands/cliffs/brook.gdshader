// The brook on the moor: brown and clear from the peat, quick, with white where it runs over stones. UV: across, metres up from the fall.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform vec3 peat = vec3(0.075, 0.056, 0.036);
uniform vec3 top = vec3(0.3);
uniform sampler2D foam_map : filter_linear_mipmap, repeat_enable, hint_default_black;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	float x = UV.x * 2.0 - 1.0;
	float run = UV.y + TIME * 1.7 * (1.0 - 0.5 * x * x);
	float a = texture(foam_map, vec2(x * 0.30 + 0.05 * sin(UV.y * 0.7), run * 0.16)).a;
	float b = texture(foam_map, vec2(x * 0.62 + 0.4, run * 0.31 + 0.2 * a)).a;
	vec3 face = normalize(vec3((a - 0.5) * 0.85 + (b - 0.5) * 0.45, 1.0, (b - 0.5) * 1.0));
	float graze = 0.07 + 0.80 * pow(1.0 - clamp(dot(-look, face) + 0.04, 0.0, 1.0), 2.6);
	float free = sun_free(at, 0.2);
	vec3 back = reflect(look, face);
	vec3 col = mix(peat * (sky_up + sun_light * free), mix(air, top, clamp(back.y * 1.6, 0.0, 1.0)), graze);
	// white only where it goes over a stone, and torn
	float stones = textureLod(drifting, vec2(x * 0.42, UV.y * 0.085), 0.0).r + 0.5 * textureLod(drifting, vec2(x * 0.8 + 0.2, UV.y * 0.21), 0.0).r;
	float net = texture(foam_map, vec2(x * 0.42, run * 0.22)).r;
	float white = smoothstep(0.0, 0.16, net - 1.0 + 0.75 * smoothstep(0.80, 1.00, stones) - 0.13);
	white = floor(white * 4.0 + 0.5) / 4.0;
	col = mix(col, vec3(0.62, 0.65, 0.62) * (sky_up * 0.8 + sun_light * free * 0.6), white * 0.36);
	ALBEDO = through_air(col, at, eye);
	ALPHA = clamp(0.70 + 0.5 * graze + white, 0.0, 1.0) * smoothstep(1.0, 0.90, abs(x));
}
