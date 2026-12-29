// The brook on the moor: brown and clear from the peat, quick, with white where it runs over stones. UV: across, metres up from the fall.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform vec3 peat = vec3(0.105, 0.070, 0.038);
uniform vec3 top = vec3(0.3);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(at - eye);
	float x = UV.x * 2.0 - 1.0;
	float run = UV.y + TIME * 1.7 * (1.0 - 0.5 * x * x);
	float a = textureLod(drifting, vec2(x * 0.09 + UV.y * 0.01, run * 0.055), 0.0).r;
	float b = textureLod(drifting, vec2(x * 0.23 + 0.4, run * 0.021 + a * 0.10), 0.0).r;
	float slope = (textureLod(drifting, vec2(x * 0.09 + UV.y * 0.01, run * 0.055 + 0.02), 0.0).r - a) * 4.0;
	vec3 face = normalize(vec3(slope, 1.0, (b - 0.5) * 1.4));
	float graze = 0.05 + 0.90 * pow(1.0 - clamp(dot(-look, face) + 0.08, 0.0, 1.0), 4.0);
	float free = sun_free(at, 0.2);
	vec3 back = reflect(look, face);
	vec3 col = mix(peat * (sky_up + sun_light * free), mix(air, top, clamp(back.y * 1.6, 0.0, 1.0)), graze);
	float stones = textureLod(drifting, vec2(x * 0.17, UV.y * 0.045), 0.0).r;
	float white = smoothstep(0.66, 0.80, stones * 0.55 + a * 0.30 + b * 0.30);
	white = floor(white * 3.0 + 0.5) / 3.0;
	col = mix(col, vec3(0.70, 0.74, 0.72) * (sky_up * 0.8 + sun_light * free * 0.6), white * 0.55);
	ALBEDO = through_air(col, at, eye);
	ALPHA = clamp(0.72 + graze + white, 0.0, 1.0) * smoothstep(1.0, 0.90, abs(x));
}
