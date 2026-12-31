// Water in the air over open sea: what a breaking crest throws up, and in a gale the smoke the wind tears off it. Cards in a square round the eye; each looks at one bit of water after
// another, and when that one breaks it rides off with the wind. INSTANCE_CUSTOM: three lucky numbers.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "../light.gdshaderinc"
#include "waves.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;      // eight pictures: four fans of torn jets, four puffs
uniform float box = 150.0;
varying vec3 at;
varying float old;
varying float strong;

float h1(float a) {
	return fract(sin(a * 78.233 + 3.1) * 4375.85);
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	vec3 luck = INSTANCE_CUSTOM.xyz;
	float gale = smoothstep(12.0, 25.0, wind);
	float life = mix(1.1, 1.9, luck.y);
	float turn = clock / life + luck.x * 13.0;
	float age = fract(turn) * life;
	float n = floor(turn);
	vec2 cell = vec2(h1(luck.x + n * 0.117), h1(luck.z + n * 0.093)) * box;
	vec2 p = floor((eye.xz - cell) / box + 0.5) * box + cell;      // always the one nearest to the eye
	float s = squeezed(p, age, 7.0) / breaks_at;                  // how it was when this card was born
	float on = smoothstep(0.92, 1.12, s) * smoothstep(5.0, 9.0, wind);
	old = age / life;
	strong = on;
	float size = 0.0;
	at = vec3(p.x, 0.0, p.y);
	bool smoke = luck.z < gale * 0.55;
	if (on > 0.05) {
		at += carried(p, 3.0);
		float up = smoke ? 0.35 + 0.5 * luck.y : 0.15 + 2.2 * luck.y * on * min(tense * 7.0, 1.0);
		at.y += up * age * 1.6 - 2.6 * age * age * (smoke ? 0.12 : 0.55) + 0.1;
		at.xz += wind_to * (wind * (smoke ? 0.75 : 0.22) * age);
		size = (smoke ? 0.6 + 1.5 * age : 0.35 + 0.75 * age) * mix(0.7, 1.35, luck.y) * min(0.4 + tense * 6.0, 1.25);
		strong *= smoke ? 0.62 : 0.95;
	}
	vec3 to = eye - at;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x) + 1e-5);
	float aside = dot(right.xz, wind_to);
	float wide = smoke ? 1.0 + 1.6 * abs(aside) : 1.0;           // torn long along the wind
	at += (right * VERTEX.x * wide + vec3(0.0, 1.0, 0.0) * (VERTEX.y * 0.72 + 0.35)) * size;
	if (!smoke) {
		at.xz += wind_to * (VERTEX.y + 0.5) * size * 0.05 * wind * 0.3;
	}
	VERTEX = size > 0.0 ? (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz : vec3(0.0, -900.0, 0.0);
	UV = (vec2(luck.x > 0.5 ? 1.0 - UV.x : UV.x, UV.y) + vec2(floor(luck.y * 3.99) + (smoke ? 4.0 : 0.0), 0.0)) * vec2(0.125, 1.0);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	float far = distance(at, eye);
	vec4 c = texture(sheet, UV);
	float stays = mix(0.20, 0.97, old);
	float a = floor(smoothstep(stays - 0.05, stays + 0.20, c.a) * strong * 4.0 + 0.5) / 4.0;
	if (a < 0.1 || far < 3.0) {
		discard;
	}
	vec3 look = (at - eye) / far;
	vec3 col = c.rgb * (sky_up * 0.72 + sun_light * sun_free(at, 2.0) * (0.34 + 0.7 * pow(max(dot(look, sun_to), 0.0), 5.0)));
	ALBEDO = through_air(min(col, vec3(0.88)), at, eye);
	ALPHA = a * 0.85 * smoothstep(3.0, 14.0, far);
}
