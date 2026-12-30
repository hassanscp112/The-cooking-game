// A small still pool under a rock. No mirror picture, that would draw the land twice: the wall behind it is known (it stands at x = wall), so the water works out for
// itself which spot of it one sees upside down, and over it the sky. Where the ground comes up it ends by itself.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform vec3 deep = vec3(0.030, 0.045, 0.036);
uniform vec3 top = vec3(0.3, 0.4, 0.5);
uniform float wall = 152.0;
uniform float wall_high = 62.0;
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	vec2 p = at.xz;
	float a = textureLod(drifting, p * 0.17 + vec2(TIME * 0.011, TIME * 0.007), 0.0).r + textureLod(drifting, p * 0.31 - vec2(TIME * 0.009, 0.0), 0.0).r;
	float b = textureLod(drifting, p * 0.17 + vec2(TIME * 0.011 + 0.02, TIME * 0.007), 0.0).r + textureLod(drifting, p * 0.31 - vec2(TIME * 0.009 - 0.02, 0.0), 0.0).r;
	vec3 face = normalize(vec3((b - a) * 0.22, 1.0, (a - 1.0) * 0.05));
	float glance = pow(1.0 - max(dot(-look, face), 0.0), 3.0);
	vec3 back = reflect(look, face);
	back.y = max(back.y, 0.02);
	vec3 above = mix(air, top, clamp(back.y * 1.6, 0.0, 1.0));
	if (back.x > 0.02) {
		float far = max(wall - at.x, 0.5) / back.x;
		float high = back.y * far;
		float along = at.z + back.z * far;
		float dark = textureLod(drifting, vec2(along * 0.045, high * 0.004), 0.0).r * 0.6 + textureLod(drifting, vec2(along * 0.21, high * 0.012 + 0.3), 0.0).r * 0.4;
		vec3 rock = mix(vec3(0.42, 0.235, 0.165), vec3(0.17, 0.115, 0.105), smoothstep(0.45, 0.56, dark));
		rock = mix(rock, vec3(0.085, 0.105, 0.045), smoothstep(2.0, 0.9, high + dark * 2.0));      // the green where the water comes out
		rock *= sky_up * 0.50 + sun_light * (clamp(-sun_to.x, 0.0, 1.0) * 0.9 * sun_free(at, 2.0) + 0.10);
		above = mix(rock, above, smoothstep(wall_high - 3.0, wall_high + 3.0, high));
	}
	vec3 col = deep * (sky_up + 0.5 * sun_light) + above * (0.22 + 0.78 * glance);
	// thin light lines where a breath of wind touches it
	float breath = textureLod(drifting, vec2(p.x * 0.9 + TIME * 0.03, p.y * 0.16), 0.0).r * smoothstep(0.50, 0.62, textureLod(drifting, p * 0.045 + TIME * 0.006, 0.0).r);
	col += air * 0.10 * smoothstep(0.50, 0.58, breath);
	ALBEDO = through_air(mix(col, vec3(0.42), plain), at, eye);
}
