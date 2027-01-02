// The brook: clear and a little brown, so the stones show until it gets deep. It mirrors what stands over it (asked from the picture itself),
// breaks what lies under it, and over the rush it runs in folds with white behind the stones. No fixed pattern: it flows.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "light.gdshaderinc"
uniform sampler2D picture : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D waves : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2DArray run_map : filter_linear, repeat_disable;      // which way it runs; 0.5, 0.5: it stands
uniform vec3 sky_top = vec3(0.3, 0.45, 0.7);                       // the sky overhead and at its rim. Wide water mirrors it; great/wood says how it looks now
uniform vec3 sky_rim = vec3(0.7, 0.8, 0.85);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 bed = bed_at(at.xz);
	at.y = bed.r - bed.g;
	VERTEX = at - vec3(0.0, drop(at.xz - CAMERA_POSITION_WORLD.xz), 0.0) - MODEL_MATRIX[3].xyz;
}

float far_at(vec2 uv, mat4 back) {
	float d = textureLod(depths, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	vec4 v = back * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

/// folds of the water, asked as fine as they can be seen from here: finer ones would only flicker as grain
vec3 fold(vec2 q, float lod) {
	return textureLod(waves, q, lod).rgb - 0.5;
}

/// three sizes of folds, drawn out along the way the water runs
void folds(vec2 p, vec2 run, float t, float seen, float much, inout vec3 a, inout vec3 b, inout vec3 c) {
	vec2 q = vec2(dot(p, vec2(run.y, -run.x)), dot(p, run));
	a += much * fold(vec2(q.x * 0.55, q.y * 0.30 - t * 0.10), seen - 1.0);
	b += much * fold(vec2(q.x * 0.9 + 0.3, q.y * 0.5 - t * 0.17), seen - 0.3);
	c += much * fold(vec2(q.x * 1.7 + 0.6, q.y * 0.8 - t * 0.42), seen + 0.5);
}

void fragment() {
	vec2 bed_ = bed_at(at.xz);
	if (bed_.g > 0.10) {
		discard;
	}
	vec4 s = spot_at(at.xz);
	float deep = max(-bed_.g, 0.0);
	float rush = smoothstep(0.35, 0.85, s.a);
	float t = TIME;
	vec2 p = at.xz;
	vec2 runs = textureLod(run_map, in_spot(p), 0.0).rg * 2.0 - 1.0;
	vec3 see = normalize(CAMERA_POSITION_WORLD - at);
	float away = length(CAMERA_POSITION_WORLD - at);
	float seen = log2(max(away * away / max(abs(CAMERA_POSITION_WORLD.y - at.y), 0.3) * 0.0042 * 256.0 * 0.5, 1.0));
	// its way turns with the brook: in steps of a sixteenth, each running straight, and one fades into the next
	float turn = (atan(runs.y, runs.x) / TAU + 1.0) * 16.0;
	float t_ = t * step(0.35, length(runs));
	vec3 a = vec3(0.0);
	vec3 b = vec3(0.0);
	vec3 c = vec3(0.0);
	float one = floor(turn) * TAU / 16.0;
	float other = one + TAU / 16.0;
	float share = smoothstep(0.25, 0.75, fract(turn));
	folds(p, vec2(cos(one), sin(one)), t_, seen, 1.0 - share, a, b, c);
	folds(p, vec2(cos(other), sin(other)), t_, seen, share, a, b, c);
	vec2 tilt = (a.xy + b.xy) * mix(0.045, 0.34, rush) + c.xy * rush * 0.60;      // a pool is nearly a mirror, over the stones it runs in folds
	float drop = max(wood_wet.y, 0.07 * smoothstep(0.3, 0.7, wood_wet.x));      // after the rain the leaves still drip
	float rings = 0.0;
	if (drop > 0.01) {                                         // rings of the rain: two sheets of them, or one sees the cells they sit in
		for (int k = 0; k < 2; k++) {
			vec2 g = k == 0 ? p * 1.5 : vec2(p.y + p.x * 0.4, p.y * 0.4 - p.x) * 1.7 + 0.37;
			vec2 cell = floor(g);
			float beat = t * 1.1 + fract(sin(dot(cell, vec2(26.7, 51.3))) * 1731.7);
			vec2 r = fract(sin(vec2(dot(cell, vec2(12.9, 78.2)), dot(cell, vec2(39.3, 11.1))) + mod(floor(beat), 97.0) * vec2(1.7, 2.3)) * 43758.5453);
			float age = fract(beat);
			vec2 o = g - cell - 0.30 - 0.40 * r;                  // it may not reach over the edge of its cell
			float ring = (length(o) - 0.05 - age * 0.24) / (0.020 + 0.004 * away);
			vec2 out_ = normalize(o + 0.001);
			// only the side of it that leans towards the sky behind shines: an arc. A whole ring with a dark middle would look like an eye
			float w = exp(-ring * ring) * (1.0 - age) * smoothstep(0.0, 0.15, age) * smoothstep(-0.1, 0.9, -dot(out_, normalize(see.xz + 0.001))) * step(fract(r.x * 7.3 + r.y * 3.1), drop) * smoothstep(6.0, 4.0, seen);
			tilt += out_ * w * 0.12;
			rings += w;
		}
	}
	vec3 face = normalize(vec3(-tilt.x, 1.0, -tilt.y));
	float mine = -VERTEX.z;
	// through it
	vec2 off = (VIEW_MATRIX * vec4(face.x, 0.0, face.z, 0.0)).xy * 0.25 * min(deep, 0.9) / max(mine, 0.6);      // as much as water of this depth bends it, no more
	off *= vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) * 0.5;
	vec2 uv = SCREEN_UV + off;
	float under = far_at(uv, INV_PROJECTION_MATRIX);
	if (under < mine) {
		uv = SCREEN_UV;
		under = far_at(uv, INV_PROJECTION_MATRIX);
	}
	float thick = max(under - mine, 0.0) * length(VERTEX) / mine;
	vec3 bed = textureLod(picture, uv, 0.0).rgb;
	float open = s.r;
	// the sun writes moving nets of light on the bed
	float gate = sun_through(at);
	float net = pow(1.0 - min(abs(fold(p * 0.34 + vec2(t * 0.02, 0.0), seen).r + fold(p.yx * 0.29 - vec2(0.0, t * 0.023), seen).g) * 2.6, 1.0), 4.0);
	bed *= 1.0 + net * gate * 0.8 * smoothstep(0.02, 0.10, deep) * exp(-deep * 1.6) * min(wood_sun.g, 1.0);
	vec3 murk = shown(vec3(0.022, 0.023, 0.014) * (wood_up * 0.8 * open + wood_sun * 0.10 * gate));
	bed = mix(murk, bed * exp(-thick * vec3(0.19, 0.21, 0.36)), exp(-thick * 0.24));
	// what it mirrors: the far bank and the crowns, and the sky only where the roof is open above it
	vec3 way = reflect(-see, face);
	way.y = abs(way.y) + 0.02;
	vec3 crowns = wood_up * vec3(0.060, 0.076, 0.040) + wood_sun * vec3(0.020, 0.026, 0.005);
	vec3 gap = wood_up * vec3(0.46, 0.54, 0.54);
	// the sky stands in it in torn pieces between the crowns, each as the gap over it is, not as a pale film
	vec2 over = (at.xz + way.xz / way.y * 16.0) / 19.0;
	vec3 hole = textureLod(gaps, over, 1.0 + clamp(seen * 0.5, 0.0, 3.0)).rgb;
	float torn = smoothstep(0.44, 0.60, hole.b * 0.6 + hole.g * 0.4 + (open - 0.55) * 0.55);
	crowns *= 0.65 + 0.9 * textureLod(gaps, over * 3.1, 2.0).g;
	// where nothing stands behind the water for a hundred metres, the sky's rim lies in it
	// asked in four directions next to each other, or the last tree of the bank draws an upright edge into the water
	vec2 along = -normalize(see.xz + vec2(1e-4));
	vec2 aside = vec2(-along.y, along.x);
	float turn_ = tilt.x * 0.22;
	float ahead = max(235.0 - away, 0.0);
	float stands = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 there = at.xz + (along + aside * (turn_ + (float(i) - 1.5) * 0.055)) * min(i == 0 || i == 3 ? 38.0 : 100.0, ahead);
		stands += smoothstep(0.84, 0.62, spot_at(there).r);
	}
	float wide = smoothstep(0.75, 0.0, stands * 0.25) * smoothstep(0.70, 0.88, open);
	vec3 sky_ = mix(sky_rim, sky_top, 1.0 - exp(-way.y * 3.6));
	vec3 mirrored = shown(mix(mix(mix(crowns, wood_air, 0.45 * smoothstep(0.30, 0.02, way.y)), gap, torn * smoothstep(0.25, 0.8, way.y)), sky_, wide));
	vec3 v = (VIEW_MATRIX * vec4(way, 0.0)).xyz;
	float step_ = 0.16;
	vec3 at_ = VERTEX;
	at_ += v * step_ * 0.5;
	for (int i = 0; i < 26; i++) {
		at_ += v * step_;
		step_ *= 1.17;
		vec4 clip = PROJECTION_MATRIX * vec4(at_, 1.0);
		vec2 on = clip.xy / clip.w * 0.5 + 0.5;
		if (clip.w < 0.05 || on.x < 0.0 || on.x > 1.0 || on.y < 0.0 || on.y > 1.0) {
			break;
		}
		float z = far_at(on, INV_PROJECTION_MATRIX);
		if (z < -at_.z && -at_.z - z < step_ * 1.6 + 0.25 && z > mine * 0.8) {
			vec2 rim = smoothstep(vec2(0.0), vec2(0.10), on) * smoothstep(vec2(1.0), vec2(0.90), on);
			mirrored = mix(mirrored, textureLod(picture, on, 0.0).rgb, rim.x * rim.y);
			break;
		}
	}
	float flat_ = 0.06 + 0.94 * smoothstep(0.03, 0.40, see.y);      // looked at along the water its small folds hide each other, or dark spots lie on it
	float f = 0.03 + 0.97 * pow(1.0 - max(dot(see, normalize(vec3(-tilt.x * flat_, 1.0, -tilt.y * flat_))), 0.0), 5.0);
	vec3 col = mix(bed, mirrored, clamp(f * 1.3 + 0.05 + rings * 0.35, 0.0, 1.0));
	col *= 1.0 + min(rings, 1.0) * 0.55;
	// sun on the folds, and white water
	float glint = pow(max(dot(reflect(-see, face), wood_sun_to), 0.0), 2200.0);
	col += min(wood_sun * gate * clouded(at) * glint * 0.5, vec3(0.50, 0.46, 0.38));
	float white = smoothstep(0.16, 0.34, c.z + b.z * 0.8 + 0.10 * smoothstep(0.16, 0.05, deep)) * rush * smoothstep(0.0, 0.05, thick);
	vec2 drawn = vec2(dot(p, vec2(sin(one), -cos(one))), dot(p, vec2(cos(one), sin(one))));
	float lace = fold(vec2(drawn.x * 4.1, drawn.y * 1.5 - t_ * 0.9), seen + 1.6).r + fold(vec2(drawn.x * 7.3 + 0.4, drawn.y * 2.9 - t_ * 1.3), seen + 2.4).g;
	white *= smoothstep(0.02, 0.24, lace + 0.12);              // bubbles in strings, not a white sheet
	white += smoothstep(0.03, 0.0, thick) * 0.55 * rush * step(0.0, c.z + 0.05);      // and round every stone it meets
	vec3 foam = shown(vec3(0.40, 0.42, 0.37) * (wood_up * 0.55 * (0.5 + 0.5 * open) + wood_sun * 0.35 * gate));
	col = mix(col, foam, clamp(white, 0.0, 1.0) * 0.62);
	vec4 air = air_to(at, CAMERA_POSITION_WORLD);
	ALBEDO = mix(col, shown(air.rgb), air.a);
	ALPHA = smoothstep(0.0, 0.05, thick);                        // no line where it begins: it only wets the earth there
}
