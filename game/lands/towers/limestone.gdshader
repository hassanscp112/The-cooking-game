// The limestone of the towers. Pale rock with a dark skin where rain runs down it and rusty drips under the overhangs, finely fluted; bushes on everything that is not
// upright; a wet dark line where the river has stood. How much sky a corner sees and at which of eight hours the sun reaches it comes with the shape.
// Corner colour: sky (r), bushes (g), moss (b), in the hollow way (a).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "res://lands/towers/lamps.gdshaderinc"
uniform float level = -1e6;
uniform float which[6];                                       // rock, its dark skin, its rusty one, bushes, moss, creepers
uniform vec3 tint[6];
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the first stuff is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.3;
uniform float skin = 0.5;                                    // how much of it is dark
uniform float flat_ = 0.10;
uniform float near_by = 1.0;                                  // 0: far towers, nobody sees the flutes
uniform float wet = 0.0;                                      // rain makes it darker
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float free;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	free = dot(CUSTOM0, hours_a) + dot(CUSTOM1, hours_b);
}

float flute(vec2 p) {
	return textureLod(drifting, p * vec2(0.115, 0.0105), 0.0).r + 0.45 * textureLod(drifting, p * vec2(0.37, 0.034) + 0.3, 0.0).r;
}

/// light that the moving water throws up under the roof
float ripples(vec2 p) {
	float t = TIME * 0.045;
	float a = textureLod(drifting, p * 0.105 + vec2(t, -t * 0.7), 0.0).r + 0.5 * textureLod(drifting, p * 0.23 - vec2(t * 0.8, t), 0.0).r;
	float b = textureLod(drifting, p.yx * 0.098 - vec2(t * 0.9, t * 0.5) + 0.4, 0.0).r + 0.5 * textureLod(drifting, p.yx * 0.21 + vec2(t, t * 0.6), 0.0).r;
	return smoothstep(0.13, 0.0, abs(a - b));
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 cut = mat3(INV_VIEW_MATRIX) * normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cut *= sign(dot(cut, way) + 1e-5);
	vec3 face = normalize(mix(normalize(way), cut, flat_));
	vec3 rough = face;
	vec3 a = abs(way);
	float turn = a.x - a.z;
	// where the wall turns from one compass side to the other the edge between the two pictures is ragged: a straight one would stand in the rock as a seam
	bool east = turn + (textureLod(drifting, vec2((at.x + at.z) * 0.11, at.y * 0.045), 0.0).r - 0.5) * 0.7 > 0.0;
	float k = smoothstep(-0.30, 0.30, turn);
	float upright = smoothstep(0.80, 0.45, abs(face.y));
	vec2 we = vec2(at.z, -at.y);
	vec2 wn = vec2(at.x + 31.0, -at.y);
	float close = smoothstep(190.0, 60.0, far) * near_by;
	if (close > 0.0 && upright > 0.0) {
		float s = 0.30 + far * 0.004;
		vec3 push = vec3(0.0);
		if (k > 0.0) {
			push.z += (flute(we - vec2(s, 0.0)) - flute(we + vec2(s, 0.0))) * k;
		}
		if (k < 1.0) {
			push.x += (flute(wn - vec2(s, 0.0)) - flute(wn + vec2(s, 0.0))) * (1.0 - k);
		}
		face = normalize(face - push * (2.6 * close * upright));
	}
	float along = max(dot(-look, face), 0.05);
	bool flat_top = a.y > max(a.x, a.z) * 1.15;
	vec2 p = flat_top ? at.xz : (east ? we : wn);
	vec3 s = stuff(which[0], p, far, along) * tint[0];
	float bite = clamp((sqrt(dot(s, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	// streaks: long, from top to bottom
	float run = 0.0;
	float rust = 0.0;
	if (k > 0.0) {
		run += k * (textureLod(drifting, vec2(we.x * 0.027, we.y * 0.0023), 0.0).r + 0.55 * textureLod(drifting, vec2(we.x * 0.12, we.y * 0.0056 + 0.3), 0.0).r);
		rust += k * (textureLod(drifting, vec2(we.x * 0.019 + 0.6, we.y * 0.0043), 0.0).r + 0.5 * textureLod(drifting, vec2(we.x * 0.095 + 0.2, we.y * 0.0085), 0.0).r);
	}
	if (k < 1.0) {
		run += (1.0 - k) * (textureLod(drifting, vec2(wn.x * 0.027 + 0.5, wn.y * 0.0023), 0.0).r + 0.55 * textureLod(drifting, vec2(wn.x * 0.12, wn.y * 0.0056 + 0.3), 0.0).r);
		rust += (1.0 - k) * (textureLod(drifting, vec2(wn.x * 0.019 + 0.1, wn.y * 0.0043), 0.0).r + 0.5 * textureLod(drifting, vec2(wn.x * 0.095 + 0.7, wn.y * 0.0085), 0.0).r);
	}
	float hall = COLOR.a;
	vec3 col = s * (0.80 + 0.40 * textureLod(drifting, vec2((at.x + at.z) * 0.006, at.y * 0.011) + 0.13, 0.0).r);
	float warm = smoothstep(0.74, 1.00, rust) * upright;
	col *= mix(vec3(1.0), tint[2], warm * 0.85);
	float edge = 1.03 - skin * 0.55;
	float dark = smoothstep(edge, edge + 0.34, run) * max(upright, hall * 0.5) * smoothstep(0.05, 0.3, COLOR.r);
	if (dark > 0.02) {
		col = mix(col, stuff(which[1], p, far, along) * tint[1], smoothstep(0.40, 0.60, dark - bite * ragged * min(dark * 5.0, 1.0)) * 0.80);
	}
	if (COLOR.b > 0.02) {
		vec3 b = stuff(which[4], p, far, along) * tint[4];
		col = mix(col, b, smoothstep(0.42, 0.58, COLOR.b * 0.95 - bite * ragged * min(COLOR.b * 6.0, 1.0)));
	}
	float open = COLOR.r;
	float bushy = 0.0;
	if (COLOR.g > 0.02) {
		// bushes: from near single leaves of creepers, from far round heads, darker between them
		float n = textureLod(drifting, p * 0.052, 0.0).r - 0.5;
		bushy = smoothstep(0.44, 0.56, COLOR.g + n * 0.9 * min(COLOR.g * 4.0, 1.0) * (1.0 - COLOR.g * 0.6) - bite * 0.4);
		if (bushy > 0.0) {
			vec3 b = stuff(which[3], p * 0.62, far, along);
			float lum = dot(b, GREY);
			b *= tint[3] * (0.72 + 0.62 * textureLod(drifting, p * 0.013 + 0.2, 0.0).r);
			if (far < 60.0) {
				b = mix(stuff(which[5], p, far, along) * tint[5], b, smoothstep(24.0, 60.0, far));
			}
			col = mix(col, b, bushy);
			vec3 lump = vec3(textureLod(drifting, p * 0.17, 0.0).r - 0.5, 0.30, textureLod(drifting, p.yx * 0.17 + 0.4, 0.0).r - 0.5);
			face = normalize(mix(face, normalize(rough + lump * 1.5), bushy));
			open *= mix(1.0, clamp(0.62 + lum * 4.0, 0.6, 1.15), bushy);
		}
	}
	// where the river has stood: wet and dark, a little green
	float line = smoothstep(1.35, 0.55, at.y + bite * 1.2 + (textureLod(drifting, p * 0.05, 0.0).r - 0.5) * 0.7);
	col *= mix(vec3(1.0), vec3(0.40, 0.43, 0.36), line);
	col *= 1.0 - 0.30 * wet * (1.0 - bushy);
	col = mix(col, vec3(0.42), plain);
	float sun = free;
	if (clouds.x > 0.0) {
		vec2 c = (at.xz - sun_to.xz / max(sun_to.y, 0.2) * at.y) * clouds.y + clouds.zw;
		sun *= 1.0 - clouds.x * smoothstep(0.42, 0.62, textureLod(drifting, c, 0.0).r);
	}
	vec3 light = from_sky(face) * open + sky_down * (1.0 - open) * mix(0.22, 0.95, hall) + from_sun(face, sun * mix(0.6, 1.0, min(open * 1.4, 1.0))) + from_fire(at, face);
	if (hall > 0.05) {
		light += from_lamps(at, face);
		float in_ = smoothstep(0.05, 0.45, sun_to.x) * smoothstep(0.02, 0.25, sun_to.y);      // the windows look east: in the morning the water throws the sun up under the roof
		if (in_ > 0.0 && far < 70.0) {
			light += sun_light * vec3(0.92, 1.0, 0.84) * ripples(at.xz + vec2(at.y * 0.4, 0.0)) * in_ * hall * smoothstep(3.0, 6.5, at.y) * smoothstep(0.02, 0.35, COLOR.r) * 0.42 * (0.4 + 0.6 * clamp(-face.y + 0.5 + face.x * 0.4, 0.0, 1.0));
		}
	}
	vec3 seen = through_air(col * light, at, eye);
	ALBEDO = mix(seen, col * light * vec3(0.72, 0.86, 0.90), 0.40 * smoothstep(500.0, 1100.0, far) * (1.0 - wet));      // the furthest ones never quite drown in the air, or they stand there as white eggs
}
