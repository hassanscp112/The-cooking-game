// The ground of the warm coast: lands/ground.gdshader, and under the water and as far as the waves run up what lands/beach/coast.gdshaderinc knows of them.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
#include "res://lands/stuff.gdshaderinc"
#include "coast.gdshaderinc"
uniform sampler2D lies : filter_linear, repeat_disable;       // how much of the second to fifth stuff
uniform sampler2D faces : filter_linear, repeat_disable;      // which way it faces (r: x, g: z), sky (b)
uniform float wide = 512.0;
uniform float which[6];
uniform vec3 tint[6];
uniform vec2 steep = vec2(0.72, 0.60);                        // from which to which slope the sixth takes over (how much it faces up)
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the first stuff is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.6;
uniform vec4 ripple = vec4(0.0);                              // waves the wind has drawn: which way (x, z), how long (m), how high
uniform vec3 foam_tint = vec3(0.86, 0.87, 0.84);
uniform vec3 wet_tint = vec3(0.68, 0.65, 0.60);
uniform vec3 top = vec3(0.3);
uniform float shines = 0.0;                                  // see lagoon.gdshader
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (not_mine(at.xz)) {
		discard;
	}
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec2 uv = abs(wide - near_at.z) < 1.0 ? in_near(at.xz) : in_far(at.xz);
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 f = texture(faces, uv).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	vec4 m = with_way(texture(lies, lying(at.xz, uv)), at.xz);
	float stone = smoothstep(steep.x, steep.y, face.y);
	vec4 c0 = coast_at(at.xz);
	float h = c0.r;
	float waves = 0.0;
	if (ripple.w > 0.0 && far < 90.0) {
		vec2 d = ripple.xy;
		float bend = texture(drifting, at.xz * 0.011).r * 9.0 + texture(drifting, at.xz * 0.043).r * 3.0;
		float k = 6.2831853 / ripple.z;
		float fine = smoothstep(90.0, 14.0, far * (ripple.z > 0.5 ? 0.5 : 1.0)) * (1.0 - stone) * (1.0 - m.r) * (1.0 - m.g) * (1.0 - m.a) * smoothstep(-0.10, -0.35, h);      // the sea draws them, not the wind
		float q = dot(at.xz, d) * k + bend * 2.4;
		waves = (cos(q) + 0.35 * cos(q * 2.0 + 0.7)) * fine;
		face = normalize(face + vec3(d.x, 0.0, d.y) * waves * ripple.w);
	}
	float along = max(dot(-look, face), 0.05);
	vec3 a = stuff(which[0], at.xz, far, along) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec3 col = a;
	for (int i = 0; i < 4; i++) {
		float w = m[i];
		if (w > 0.02) {
			vec3 b = stuff(which[i + 1], at.xz, far, along) * tint[i + 1];
			float on = w - bite * ragged * min(w * 6.0, 1.0);
			col = mix(col, b, smoothstep(0.46, 0.54, on));
		}
	}
	if (stone > 0.02) {
		vec3 b = stuff(which[5], side_of(at, face), far, 0.8) * tint[5];
		col = mix(col, b, smoothstep(0.46, 0.54, stone - bite * ragged * min(stone * 6.0, 1.0)));
	}
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at, 0.0);
	vec3 over = from_sky(vec3(0.0, 1.0, 0.0)) * mix(f.b, max(f.b, 0.8), c0.b) + from_sun(vec3(0.0, 1.0, 0.0), free);
	vec4 w = vec4(-1.0, 0.0, 0.0, 0.0);
	if (h < 0.80 && h > -0.4) {
		w = wash(at.xz, h, far);
		float sea_ = smoothstep(-14.0, -7.0, c0.g);              // on banks far out the waves do not run up
		w *= vec4(1.0, sea_, (1.0 - c0.b) * sea_, (1.0 - c0.b) * sea_);
		w.x = mix(-1.0, w.x, step(0.5, sea_));
	}
	float wet = max(w.y, smoothstep(0.02, -0.05, h));
	col *= mix(vec3(1.0), wet_tint, smoothstep(0.10, 0.75, wet - bite * 0.4) * mix(1.0, 0.25, smoothstep(-0.05, -0.45, h)));
	col *= mix(vec3(1.0), vec3(0.88, 1.0, 1.22), smoothstep(-0.05, -0.45, h) * (1.0 - c0.b));      // coral sand under water has no yellow dust on it
	vec3 light = from_sky(face) * f.b + from_sun(face, free) + from_fire(at, face);
	float deep = max(-h, 0.0);
	if (deep > 0.0 && c0.b < 0.9 && far < 160.0) {
		light *= 1.0 - 0.13 * smoothstep(0.05, 0.4, deep) + dance(at.xz, deep) * 0.50 * free * smoothstep(160.0, 50.0, far) * (1.0 - c0.b);
	}
	col *= light;
	if (w.x > 0.0) {
		deep = max(deep, w.x * smoothstep(-0.40, -0.12, h));
		w.w *= smoothstep(-0.12, 0.0, h);                      // out there the sheet mirrors
	}
	if (deep > 0.0) {
		col = in_water(col, deep, look, c0.b, over);
	}
	if (w.w > 0.0) {                                           // wet sand is a mirror for a moment
		vec3 back = reflect(look, normalize(vec3(0.0, 1.0, 0.0) + (face - vec3(0.0, 1.0, 0.0)) * 0.35));
		vec3 sky = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y));
		float graze = pow(1.0 - clamp(-look.y, 0.0, 1.0), 4.0);
		col = mix(col, sky, clamp(w.w, 0.0, 1.0) * mix(0.04, 0.62, graze));
		col += sun_light * pow(max(dot(back, sun_to), 0.0), 60.0) * free * 0.7 * w.w;
	}
	col = mix(col, foam_tint * over + vec3(0.012, 0.085, 0.130) * shines * step(-0.02, w.x), w.z * 0.88 * (1.0 - stone));
	ALBEDO = through_air(col, at, eye);
}
