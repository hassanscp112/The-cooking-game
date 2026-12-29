// A small still pool under a rock. No mirror picture: it is dark, and towards the sky side it takes the sky's colour. Where the ground comes up it ends by itself.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform vec3 deep = vec3(0.045, 0.060, 0.045);
uniform vec3 top = vec3(0.3, 0.4, 0.5);
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(at - eye);
	vec2 p = at.xz;
	float a = textureLod(drifting, p * 0.17 + vec2(TIME * 0.011, TIME * 0.007), 0.0).r + textureLod(drifting, p * 0.31 - vec2(TIME * 0.009, 0.0), 0.0).r;
	float b = textureLod(drifting, p * 0.17 + vec2(TIME * 0.011 + 0.02, TIME * 0.007), 0.0).r + textureLod(drifting, p * 0.31 - vec2(TIME * 0.009 - 0.02, 0.0), 0.0).r;
	vec3 face = normalize(vec3((b - a) * 0.35, 1.0, (a - 1.0) * 0.06));
	float glance = pow(1.0 - max(dot(-look, face), 0.0), 4.0);
	vec3 back = reflect(look, face);
	vec3 above = mix(air, top, clamp(back.y * 1.6, 0.0, 1.0));
	// the wall behind it stands in the water: the lower half of what one sees is rock
	float rock = smoothstep(0.55, 0.40, back.y + (a - 1.0) * 0.3) * step(0.0, back.x);
	above = mix(above, vec3(0.20, 0.13, 0.11) * (sky_up + sun_light * 0.3), rock);
	vec3 col = deep * (sky_up + 0.4 * sun_light) + above * (0.10 + 0.75 * glance);
	ALBEDO = through_air(mix(col, vec3(0.42), plain), at, eye);
}
