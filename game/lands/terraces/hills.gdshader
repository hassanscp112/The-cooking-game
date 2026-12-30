// The ground of the terraces' land, near and far. Like ground.gdshader, and besides: fields painted on far slopes, step by step, each level one with the sky in it.
// lies: wood (r), way or bare earth (g), second grass (b), fields (a).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "sky_in_water.gdshaderinc"
uniform sampler2D lies : filter_linear, repeat_disable;
uniform sampler2D faces : filter_linear, repeat_disable;
uniform float wide = 512.0;
uniform float which[6];
uniform vec3 tint[6];
uniform vec2 steep = vec2(0.72, 0.60);
uniform vec2 usual = vec2(0.42, 0.10);
uniform float ragged = 1.6;
uniform float tall = 1.45;                                   // how high the painted steps are
uniform float lanes = 41.0;                                  // and how long about one field is
uniform vec3 bank_tint = vec3(0.17, 0.19, 0.09);
uniform vec3 young = vec3(0.27, 0.34, 0.14);
uniform vec3 fern = vec3(0.21, 0.12, 0.085);
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (not_mine(at.xz)) {
		discard;
	}
	vec2 uv = on_faces(at.xz, wide);
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 f = texture(faces, uv).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	vec4 m = with_way(texture(lies, lying(at.xz, uv)), at.xz);
	m.a *= mix(1.0, smoothstep(110.0, 280.0, far), folds);      // on the big map one can ride up to the slopes that were painted to be seen from far away
	float stone = smoothstep(steep.x, steep.y, face.y);
	float along = max(dot(-look, face), 0.05);
	vec3 a = stuff(which[0], at.xz, far, along) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec3 col = a;
	for (int i = 2; i >= 0; i--) {
		float w = m[i];
		if (w > 0.02) {
			vec3 b = stuff(which[i + 1], at.xz, far, along) * tint[i + 1];
			col = mix(col, b, smoothstep(0.46, 0.54, w - bite * ragged * min(w * 6.0, 1.0)));
		}
	}
	if (stone > 0.02) {
		vec3 b = stuff(which[5], side_of(at, face), far, 0.8) * tint[5];
		col = mix(col, b, smoothstep(0.46, 0.54, stone - bite * ragged * min(stone * 6.0, 1.0)));
	}
	float free = sun_free(at, 0.0);
	vec3 light = from_sky(face) * f.b + from_sun(face, free) + from_fire(at, face);
	col = mix(col, vec3(0.42), plain) * light;
	if (m.a > 0.4) {
		float y = (at.y + textureLod(drifting, at.xz * 0.004, 0.0).r * 9.0) / tall;
		float k = floor(y);
		float g = y - k;
		float soft = clamp(fwidth(y) * 0.8, 0.02, 1.0);
		vec2 d = normalize(face.xz + 1e-4);
		float lane = dot(at.xz, vec2(-d.y, d.x)) / lanes + k * 0.37 + textureLod(drifting, at.xz * 0.002, 0.0).r * 6.0;
		float luck = rnd(vec2(k, floor(lane)));
		vec3 back = reflect(look, vec3(0.0, 1.0, 0.0));
		back.y = max(back.y, 0.004);
		float steep_ = clamp(-look.y, 0.0, 1.0);
		vec3 water = mix(vec3(0.10, 0.085, 0.065) * (sky_up + sun_light * sun_to.y * free), sky_look(normalize(back)), mix(0.10, 0.94, pow(1.0 - steep_, 2.3)));
		vec3 flat_light = from_sky(vec3(0.0, 1.0, 0.0)) + from_sun(vec3(0.0, 1.0, 0.0), free);
		water = mix(water, young * mix(0.7, 1.2, fract(luck * 7.0)) * flat_light, step(0.74, luck) * clamp(0.14 / max(steep_, 0.1), 0.2, 0.85));
		water = mix(water, fern * flat_light, step(0.94, luck) * 0.6);
		float share = mix(0.70, 0.48, smoothstep(0.95, 0.80, face.y));      // of the step is water, the rest its bank
		float on = smoothstep(share + soft, share - soft, g) * smoothstep(0.0, soft * 1.5, g);
		on = mix(on, share * 0.85, smoothstep(0.35, 0.9, soft));
		vec3 bank = bank_tint * (0.75 + 0.6 * textureLod(drifting, at.xz * 0.05, 0.0).r) * light * 1.15;
		vec3 step_ = mix(bank, water, on);
		col = mix(col, step_, smoothstep(0.46, 0.54, m.a - bite * 0.5));
	}
	ALBEDO = through_air(col, at, eye);
}
