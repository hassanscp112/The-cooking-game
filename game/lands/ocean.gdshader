// The open sea of the big map (lands/realm.gd), for looking at from the land: a plain sheet that mirrors the sky's colours. Waves, surf and foam are the coast lands' own (lands/sea).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "light.gdshaderinc"
uniform vec3 top = vec3(0.3);
uniform vec3 deep = vec3(0.018, 0.085, 0.120);
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec2 p = at.xz * 0.021;
	vec2 n = vec2(textureLod(drifting, p + TIME * vec2(0.011, 0.004), 0.0).r - textureLod(drifting, p * 1.7 - TIME * vec2(-0.009, 0.013), 0.0).r, textureLod(drifting, p.yx * 1.3 + TIME * 0.010, 0.0).r - textureLod(drifting, p * 0.7 + 0.4, 0.0).r);
	n += 0.5 * vec2(textureLod(drifting, p * 6.0 + TIME * 0.03, 0.0).r - 0.5, textureLod(drifting, p.yx * 7.0 - TIME * 0.03, 0.0).r - 0.5) * smoothstep(400.0, 60.0, far);
	vec3 face = normalize(vec3(n.x * 0.35, 1.0, n.y * 0.35));
	vec3 back = reflect(look, face);
	back.y = abs(back.y) + 0.02;
	vec3 sky = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y));
	float free = sun_free(at, 0.0);
	vec3 col = mix(deep * (sky_up + sun_light * free * max(sun_to.y, 0.0)), sky, mix(0.04, 0.9, pow(1.0 - clamp(dot(-look, face), 0.0, 1.0), 4.0)));
	col += sun_light * free * 0.4 * step(0.5, pow(max(dot(back, sun_to), 0.0), 180.0));
	ALBEDO = through_air(col, at, eye);
}
