// Grey mud that is slowly boiling: skins that swell up, burst, and leave a ring that sinks back. Corner colour: luck (r).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
uniform float which = 13.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 top = vec3(0.3);
uniform float plain = 0.0;
varying vec3 at;
varying flat float luck;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	luck = COLOR.r;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 face = vec3(0.0, 1.0, 0.0);
	float dark = 0.0;
	float gloss = 0.35;
	vec2 slow = vec2(textureLod(drifting, at.xz * 0.21 + TIME * 0.004, 0.0).r, textureLod(drifting, at.zx * 0.21 - TIME * 0.003, 0.0).r) - 0.5;
	face.xz += slow * 0.5;
	for (int i = 0; i < 2; i++) {                             // two sizes of bubbles
		float wide_ = i == 0 ? 0.95 : 0.42;
		vec2 p = at.xz / wide_ + luck * 9.0 + float(i) * 3.7;
		vec2 cell = floor(p);
		float fast = 0.16 + 0.20 * rnd(cell + 3.0);
		float t = TIME * fast * (i == 0 ? 1.0 : 1.9) + rnd(cell) * 9.0;
		float n = floor(t);
		t = fract(t);
		vec2 c = cell + 0.34 + 0.32 * vec2(rnd(cell + n * 5.0 + 11.0), rnd(cell + n * 3.0 + 27.0));
		vec2 o = (p - c) * wide_;
		o *= 1.0 + 0.30 * (textureLod(drifting, o * 0.9 + n * 0.37, 0.0).r - 0.5);
		float r = length(o);
		float big = wide_ * 0.30 * smoothstep(0.0, 0.50, t);
		if (rnd(cell + n * 9.0 + 5.0) > 0.42) {              // most of it lies still
			continue;
		}
		if (t < 0.52) {                                      // it swells
			if (r < big) {
				vec2 s = o / big;
				face = normalize(vec3(s.x * 0.95, sqrt(max(1.0 - dot(s, s), 0.05)), s.y * 0.95));
				gloss = 0.75;
			} else {
				dark = max(dark, 0.35 * smoothstep(big + 0.05, big, r));
			}
		} else {                                             // it has burst: a hole, then a torn ring that runs out
			float g = (t - 0.52) / 0.48;
			float ring = wide_ * (0.27 + 0.16 * g);
			float k = (r - ring) / (0.035 + 0.03 * g);
			float torn = smoothstep(0.38, 0.62, textureLod(drifting, vec2(atan(o.y, o.x) * 0.16 + n * 0.3, 0.2), 0.0).r);
			float wave = exp(-k * k) * (1.0 - g) * (0.35 + 0.65 * torn);
			face.xz += o / max(r, 0.01) * k * wave * 1.3;
			dark = max(dark, 0.55 * smoothstep(wide_ * 0.20, 0.0, r) * smoothstep(0.35, 0.0, g));
		}
	}
	face = normalize(face);
	vec3 col = stuff(which, at.xz + slow * 0.4, far, max(-look.y, 0.1)) * tint * (1.0 - dark);
	float free = sun_free(at, 0.1);
	col *= from_sky(face) + from_sun(face, free) + from_fire(at, face);
	vec3 back = reflect(look, face);
	vec3 shine = mix(air, top, smoothstep(0.0, 0.7, abs(back.y)));
	col = mix(col, shine, gloss * (0.10 + 0.55 * pow(1.0 - clamp(dot(-look, face), 0.0, 1.0), 4.0)));
	col += sun_light * free * 0.35 * step(0.6, pow(max(dot(back, sun_to), 0.0), 40.0)) * gloss;
	col = mix(col, vec3(0.42), plain);
	ALBEDO = through_air(col, at, eye);
}
