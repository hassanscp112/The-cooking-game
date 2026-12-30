// The warm sea at the foot of the low land, seen from high up. Corner colour r: how deep.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform vec3 top = vec3(0.3);
uniform vec3 deep = vec3(0.020, 0.075, 0.088);
uniform vec3 shoal = vec3(0.17, 0.25, 0.19);
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level) {
		discard;
	}
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float a = textureLod(drifting, at.xz * vec2(0.0062, 0.0021) + TIME * 0.0011, 0.0).r;
	float b = textureLod(drifting, at.xz * vec2(0.031, 0.011) - TIME * 0.0032, 0.0).r;
	float c = textureLod(drifting, at.xz * vec2(0.0011, 0.0006), 0.0).r;
	float calm = smoothstep(3200.0, 500.0, far);
	vec3 face = normalize(vec3((a - 0.5) * 0.10 + (b - 0.5) * 0.12 * calm, 1.0, (b - a) * 0.08));
	vec3 back = reflect(look, face);
	back.y = abs(back.y);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.5, back.y));
	float graze = 0.04 + 0.50 * pow(1.0 - clamp(-look.y, 0.0, 1.0), 5.0);
	vec3 light = sky_up + sun_light * max(sun_to.y, 0.0);
	vec3 col = mix(mix(shoal, deep, smoothstep(0.05, 0.75, COLOR.r)) * light * (0.90 + 0.25 * c), shine, graze);
	col += sun_light * smoothstep(0.965, 0.998, dot(back, sun_to)) * 0.85 * (0.4 + 0.6 * step(0.52, b));
	float surf = COLOR.r * 9.0 + (a - 0.5) * 1.2 + 0.35 * sin(TIME * 0.35 + at.z * 0.012);
	float foam = step(surf, 0.75) + step(abs(surf - 1.55), 0.16) * step(0.45, b);
	col = mix(col, vec3(0.84, 0.86, 0.80) * (sky_up * 0.7 + sun_light * 0.45), clamp(foam, 0.0, 1.0) * 0.75);
	ALBEDO = through_air(col, at, eye);
}
