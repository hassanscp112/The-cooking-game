// The desert's floor. Like lands/ground.gdshader, and on it what the wind draws: small ripples that fork and end, wide low waves on open places, and long
// streaks of redder and paler sand.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
uniform sampler2D lies : filter_linear, repeat_disable;       // how much of the second to fifth stuff
uniform sampler2D faces : filter_linear, repeat_disable;      // which way it faces (r: x, g: z), sky (b)
uniform float wide = 512.0;
uniform float which[6];
uniform vec3 tint[6];
uniform vec2 steep = vec2(0.72, 0.60);
uniform vec2 usual = vec2(0.42, 0.10);
uniform float ragged = 1.6;
uniform vec2 wind = vec2(0.90, -0.44);
uniform float ripples = 0.0;                                  // how high they stand
uniform vec4 damp = vec4(0.0, 0.0, 0.0, 0.0);               // where the spring is (x, z), how far it wets the sand, how much
uniform float damp_green = 13.0;                             // what grows on wet ground
uniform vec3 hollow = vec3(1e6, 0.0, 0.0);                      // where the gorge is: x from here on, z from, z to
uniform float snakes = 0.0;                                   // how much sand the wind drives over the ground in thin snakes
uniform float plain = 0.0;
uniform bool by_hand = false;                                 // a computer without a graphics card mixes pictures in whole steps, and a small shadow gets stairs
varying vec3 at;

float shade_of(ivec2 c) {
	return dot(texelFetch(shade_near_a, c, 0), hours_a) + dot(texelFetch(shade_near_b, c, 0), hours_b);
}

/// sun_free of light.gdshaderinc, for the ground by one's feet
float free_here() {
	vec2 g = in_near(at.xz) * vec2(textureSize(shade_near_a, 0)) - 0.5;
	ivec2 c = ivec2(floor(g));
	vec2 k = fract(g);
	float s = mix(mix(shade_of(c), shade_of(c + ivec2(1, 0)), k.x), mix(shade_of(c + ivec2(0, 1)), shade_of(c + ivec2(1, 1)), k.x), k.y);
	s = s * s * SHADE_MOST;
	return 1.0 - smoothstep(0.0, 0.18 + 0.10 * s, s);
}

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

/// waves about `long` metres apart: how much the ground leans, along the wind. Two sets that cross at a sharp angle make them fork and end.
float waves(vec2 p, float long, float bend) {
	float k = 6.2831853 / long;
	vec2 a = normalize(wind + vec2(0.13, 0.25)) * k;
	vec2 b = normalize(wind - vec2(0.10, 0.21)) * k * 1.06;
	float qa = dot(p, a) + bend;
	float qb = dot(p, b) - bend * 0.7;
	float clear = smoothstep(2.0, 0.7, fwidth(qa));
	if (clear <= 0.0) {
		return 0.0;
	}
	vec2 z = vec2(cos(qa), sin(qa)) + 0.75 * vec2(cos(qb), sin(qb));
	float much = min(length(z), 1.0);
	float q = atan(z.y, z.x);
	return (cos(q) + 0.40 * cos(q * 2.0 + 0.9)) * much * clear;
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
	float stone = smoothstep(steep.x, steep.y, face.y);
	float n1 = textureLod(drifting, at.xz * 0.0041, 0.0).r;
	float n2 = textureLod(drifting, at.xz * 0.019 + 0.4, 0.0).r;
	float crest = 0.0;
	if (ripples > 0.0) {
		float sandy = (1.0 - stone) * (1.0 - smoothstep(0.2, 0.6, m.r)) * (1.0 - m.g) * (1.0 - 0.8 * smoothstep(0.5, 0.75, m.a));
		float leaning = smoothstep(0.995, 0.96, face.y);
		float where = clamp(smoothstep(0.42, 0.62, n2) + leaning, 0.0, 1.0) * smoothstep(0.76, 0.86, face.y);
		float bend = (texture(drifting, at.xz * 0.021).r * 9.0 + texture(drifting, at.xz * 0.083).r * 2.6);
		float small = waves(at.xz, 0.17, bend * 1.6) * where;
		float broad = waves(at.xz + 7.0, 2.3, bend * 0.55) * smoothstep(0.62, 0.45, n2) * 0.55;
		float w = (small + broad) * sandy;
		face = normalize(face + vec3(wind.x, 0.0, wind.y) * w * ripples);
		crest = w;
	}
	float along = max(dot(-look, face), 0.05);
	vec3 a = stuff(which[0], at.xz, far, along) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec2 streak = vec2(dot(at.xz, wind), dot(at.xz, vec2(-wind.y, wind.x)));
	float n3 = textureLod(drifting, streak * vec2(0.0022, 0.013) + 0.2, 0.0).r;
	a *= mix(vec3(0.90, 0.86, 0.86), vec3(1.07, 1.10, 1.12), smoothstep(0.30, 0.70, 0.55 * n3 + 0.45 * n1)) * (1.0 + 0.05 * crest);
	vec3 col = a;
	for (int i = 0; i < 4; i++) {
		float w = m[i];
		if (w > 0.02) {
			vec3 b;
			if (i == 1) {                                     // cracked mud keeps its size: two nets of cracks over each other would cross
				b = textureLod(tiles, vec3(at.xz * 0.36, which[2]), max(log2(max(far, 0.4) * 0.18) + 0.35 - 0.6 * log2(max(along, 0.12)), 0.0)).rgb * tint[2];
			} else {
				b = stuff(which[i + 1], at.xz, far, along) * tint[i + 1];
			}
			float on = w - bite * ragged * min(w * 6.0, 1.0);
			col = mix(col, b, smoothstep(0.46, 0.54, on));
		}
	}
	if (stone > 0.02) {
		vec3 b = stuff(which[5], side_of(at, face), far, 0.8) * tint[5];
		col = mix(col, b, smoothstep(0.46, 0.54, stone - bite * ragged * min(stone * 6.0, 1.0)));
	}
	if (damp.w > 0.0) {
		float d = distance(at.xz * vec2(1.0, 1.25), damp.xy * vec2(1.0, 1.25)) / damp.z + (n2 - 0.5) * 0.9 + (textureLod(drifting, at.xz * 0.11, 0.0).r - 0.5) * 0.5;
		if (d < 1.4) {
			vec3 b = stuff(damp_green, at.xz, far, along);
			col = mix(col, b, smoothstep(0.46, 0.54, smoothstep(0.90, 0.45, d) * 0.9 - bite * ragged) * damp.w);
			col *= mix(1.0, 0.46, smoothstep(1.25, 0.70, d) * damp.w);
		}
	}
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at, 0.0);
	if (by_hand && far < 40.0 && max(abs(at.x), abs(at.z)) < 250.0) {
		free = free_here();
	}
	vec3 glow = vec3(1.0, 0.68, 0.49) * (sky_up * 0.85 + sun_light * 0.75 * smoothstep(0.05, 0.65, sun_to.y)) * smoothstep(0.62, 0.36, f.b) * smoothstep(hollow.x - 1.0, hollow.x + 1.0, at.x) * step(hollow.y, at.z) * step(at.z, hollow.z) * 0.62;      // from wall to wall down into the gorge
	col *= from_sky(face) * f.b + glow + from_sun(face, free) + from_fire(at, face);
	if (snakes > 0.0 && far < 260.0) {
		vec2 g = vec2(dot(at.xz, wind), dot(at.xz, vec2(-wind.y, wind.x)));
		float gust = textureLod(drifting, g * vec2(0.0036, 0.0060) - vec2(TIME * 0.016, 0.0), 0.0).r;
		float side = g.y + 5.0 * textureLod(drifting, vec2(g.x * 0.011 - TIME * 0.05, g.y * 0.02), 0.0).r;
		float snake = textureLod(drifting, vec2(g.x * 0.017 - TIME * 0.135, side * 0.115), 0.0).r + 0.4 * textureLod(drifting, vec2(g.x * 0.06 - TIME * 0.45, side * 0.37), 0.0).r;
		float veil = smoothstep(0.78, 1.10, snake) * smoothstep(0.44, 0.64, gust) * (1.0 - stone) * smoothstep(2.0, 9.0, far) * smoothstep(0.20, 0.06, look.y + 0.10);
		vec3 dust = vec3(0.60, 0.46, 0.38) * (sky_up * f.b + sun_light * free * 0.75);
		col = mix(col, dust, min(veil * snakes, 0.75));
	}
	ALBEDO = through_air(col, at, eye);
}
