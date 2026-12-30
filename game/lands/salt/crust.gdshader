// The salt flat: plates of white crust with ridges between them (tools/art/lands/salt_net.py), the thin water that stands on them after rain and mirrors
// everything, the round holes full of brine, and the shore of mud, sand and old reef round it. One level sheet: ridges, water and holes are all worked out here.
// lies: how low the crust lies (r, 1 lowest: there the water stands first), sand (g), reef and gravel (b), how far it is to the middle of the way (a).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "crust.gdshaderinc"
uniform sampler2D lies : filter_linear, repeat_disable;
uniform sampler2D faces : filter_linear, repeat_disable;      // which way it faces (r: x, g: z), sky (b)
uniform sampler2D mirror : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D holes : filter_linear, repeat_disable, hint_default_black;      // one hole from above: how deep (r), the swollen rim (g)
uniform vec3 top = vec3(0.3);
uniform mat4 into;
uniform float mirrored = 0.0;
uniform float wide = 512.0;
uniform float way_wide = 5.0;                                // metres to each side of the way that the picture knows
uniform float which[8];                                      // plate, ridge, mud with salt, sand, reef gravel, steep rock, a hole's wall, second steep rock
uniform vec3 tint[8];
uniform vec2 usual = vec2(0.42, 0.10);
uniform float heat = 0.0;                                    // how much the air shivers over the hot flat: far ground turns into sky
uniform float breeze = 0.0;                                  // 0: a perfect mirror
uniform vec4 rings[12];                                      // rings in the water: x, z, how old (s), how strong
uniform vec4 pools[5];                                       // the holes: x, z, half their width, how they are turned
uniform float sparkle = 0.5;
uniform float streaks = 0.0;                                 // 1: the fourth channel of `lies` is burnt red scree on a fire mountain, not the way
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

vec3 mirrored_in(vec3 look, float far, vec2 push) {
	vec3 back = reflect(look, normalize(vec3(push.x * 1.6, 1.0, push.y * 1.6)));
	back.y = abs(back.y);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, pow(clamp(back.y / 0.7, 0.0, 1.0), 0.55));
	if (mirrored > 0.0) {
		vec4 m = into * vec4(at.x, 0.0, at.z, 1.0);
		vec2 uv = vec2(m.x, -m.y) / m.w * 0.5 + 0.5 + push * vec2(0.5, 1.1) / (1.0 + far * 0.02);
		shine = mix(shine, texture(mirror, clamp(uv, 0.002, 0.998)).rgb, mirrored);
	}
	return shine;
}

/// `rnd` runs in even slants from cell to cell: good for grain, but glints set by it stand in rows
float cast(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

/// a stuff that lies there in two ways, one of them turned, in patches: or one sees the same grains again every two metres
vec3 strewn(float layer, vec2 p, float far, float along) {
	vec3 a = stuff(layer, p, far, along);
	float share = smoothstep(0.47, 0.53, textureLod(drifting, p * 0.037 + 0.21, 0.0).r + (textureLod(drifting, p * 0.31, 0.0).r - 0.5) * 0.35);
	if (share <= 0.0 || far > 60.0) {
		return a;
	}
	return mix(a, stuff(layer, vec2(p.x * 0.79 - p.y * 0.61, p.x * 0.61 + p.y * 0.79) + 0.37, far, along), share);
}

void fragment() {
	if (not_mine(at.xz)) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < 0.0 && at.y < 0.02 && max(abs(at.x), abs(at.z)) < 256.0) {                          // the mirror's eye looks from under the flat
		discard;
	}
	vec2 uv = on_faces(at.xz, wide);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 f = texture(faces, uv).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	vec3 hill = face;
	vec4 m = with_way(texture(lies, lying(at.xz, uv)), at.xz);
	float off = (m.a * 2.0 - 1.0) * way_wide;                    // from the middle of the way
	float on_way = step(0.004, m.a) * step(m.a, 0.996) * (1.0 - streaks) * smoothstep(255.0, 246.0, max(abs(at.x), abs(at.z)));
	float along = max(dot(-look, face), 0.05);
	float grain = textureLod(drifting, at.xz * 0.21, 0.0).r - 0.5;
	float feet = on_way * step(0.10, m.b);                       // a path for feet up the island, not for wheels
	on_way *= 1.0 - feet;
	float broad = textureLod(drifting, at.xz * 0.0058, 0.0).r * 0.6 + textureLod(drifting, at.xz * 0.0017 + 0.3, 0.0).r * 0.4;
	float salty = 1.0 - smoothstep(0.30, 0.46, max(m.g, m.b) + grain * 0.22);

	// ------------------------------------------------ the crust
	vec4 n = crust_at(at.xz, far, look);
	float ruts = on_way * (smoothstep(0.17, 0.10, abs(abs(off + grain * 0.10) - 0.70)) * 0.9 + smoothstep(0.42, 0.10, abs(off)) * 0.30);
	float worn = on_way * smoothstep(1.75, 1.15, abs(off + grain * 0.6));
	n.r *= 1.0 - worn;                                          // wheels have ground the ridges away: no line runs across the way
	n.gb = mix(n.gb, vec2(0.5), worn);
	float high = mix(n.r, 0.03, ruts) * salty;
	vec2 slope = (n.gb - 0.5) / 0.9 * salty;
	face = normalize(face - vec3(slope.x, 0.0, slope.y) * 2.1);
	vec3 a = strewn(which[0], at.xz, far, along) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec3 b = stuff(which[1], at.xz, far, along) * tint[1];
	vec3 col = mix(a, b, smoothstep(0.20, 0.42, n.r + bite * 0.25));
	col *= 1.0 - 0.17 * smoothstep(0.06, 0.20, n.r) * smoothstep(0.46, 0.26, n.r);      // dust and shade along the foot of every ridge, also when no sun shows it
	col *= (1.0 + (n.a - 0.5) * 0.11) * (0.90 + 0.20 * broad);
	col = mix(col, stuff(which[2], at.xz, far, along) * tint[2], max(ruts * 0.42, worn * 0.12));

	// ------------------------------------------------ the holes full of brine
	float brine = 0.0;
	vec3 deep_col = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		vec2 o = at.xz - pools[i].xy;
		float s = pools[i].z;
		if (s > 0.0 && max(abs(o.x), abs(o.y)) < s * 1.42) {
			float c = cos(pools[i].w);
			float d = sin(pools[i].w);
			mat2 turn = mat2(vec2(c, d), vec2(-d, c)) * (0.5 / s);
			vec2 q = turn * o + 0.5;
			vec4 h = textureLod(holes, q, 0.0);
			float rim = h.g;
			col = mix(col, b * 1.04, smoothstep(0.2, 0.6, rim));
			high = max(high * (1.0 - smoothstep(0.0, 0.05, h.r)), rim * 0.9);
			vec2 e = vec2(1.0 / 128.0, 0.0);
			vec2 g = vec2(textureLod(holes, q + e.xy, 0.0).g - textureLod(holes, q - e.xy, 0.0).g, textureLod(holes, q + e.yx, 0.0).g - textureLod(holes, q - e.yx, 0.0).g);
			face = normalize(face - vec3(dot(g, vec2(c, -d)), 0.0, dot(g, vec2(d, c))) * 1.0);
			brine = smoothstep(0.012, 0.030, h.r);
			if (brine > 0.0) {                                  // look through the water until the wall or the bottom comes
				vec3 down = refract(look, vec3(0.0, 1.0, 0.0), 0.75);
				float t = 0.0;
				vec3 p = vec3(0.0);
				for (int k = 0; k < 14; k++) {
					p = down * t;
					float bottom = textureLod(holes, q + turn * p.xz, 0.0).r * HOLE_DEEP;
					float gap = bottom + p.y;
					if (gap < 0.02) {
						break;
					}
					t += max(gap * 0.55, 0.05);
				}
				vec2 round_ = q + turn * p.xz - 0.5;
				vec3 wall = stuff(which[6], mix(vec2(atan(round_.y, round_.x) * s * 0.5, p.y * 1.2), at.xz + p.xz, smoothstep(0.70, 0.86, -p.y / HOLE_DEEP)) * 0.8, far, 0.7) * tint[6];
				float terrace = 0.86 + 0.14 * smoothstep(0.35, 0.5, abs(fract(p.y * 2.3 + grain * 0.2) - 0.5) * 2.0);
				vec3 sinks = exp(-(t - p.y * 0.8) * vec3(1.35, 0.30, 0.24));
				vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) + from_sun(vec3(0.0, 1.0, 0.0), sun_free(at, 0.0));
				deep_col = wall * terrace * light * sinks + vec3(0.012, 0.052, 0.060) * light * (1.0 - sinks);
			}
			break;
		}
	}

	// ------------------------------------------------ mud, sand, reef
	float muddy = smoothstep(0.30, 0.38, m.g + bite * 0.30 + grain * 0.10);
	if (muddy > 0.01) {
		vec3 mud = stuff(which[2], at.xz, far, along) * tint[2];
		col = mix(col, mix(mud, a, smoothstep(0.55, 0.62, broad + bite * 0.8 + grain * 0.5) * 0.8), muddy);
	}
	if (m.g > 0.40) {
		vec3 c = strewn(which[3], at.xz, far, along) * tint[3];
		float rim = textureLod(drifting, vec2(at.y * 0.045, 0.37), 0.0).r;      // the shores of an older, deeper lake: pale bands all at one height
		c = mix(c, a * vec3(0.92, 0.88, 0.80), smoothstep(0.60, 0.66, rim + bite * 0.35 + grain * 0.12) * 0.55 * smoothstep(2.0, 6.0, at.y));
		col = mix(col, c, smoothstep(0.52, 0.60, m.g + bite * 0.35 + grain * 0.16));
		col = mix(col, stuff(which[2], at.xz, far, along) * tint[2], ruts * 0.6 + worn * 0.35);
	}
	if (m.b > 0.10) {
		vec3 c = strewn(which[4], at.xz, far, along) * tint[4];
		if (streaks > 0.0) {
			vec3 burnt = stuff(which[7], at.xz, far, along) * mix(tint[7], tint[6], smoothstep(0.42, 0.62, textureLod(drifting, vec2(at.y * 0.004 + broad * 0.6, at.x * 0.0013), 0.0).r));
			c = mix(c, burnt, smoothstep(0.44, 0.56, m.a + bite * 0.3));
		}
		c = mix(c, (c * 0.45 + vec3(0.285, 0.250, 0.205)) * (0.92 + 0.16 * broad), feet * 0.85 * smoothstep(1.05, 0.45, abs(off) + grain * 0.9 + bite * 0.5));
		col = mix(col, c, smoothstep(0.42, 0.52, m.b + bite * 0.45 + grain * 0.12));
	}
	float stone = smoothstep(0.80, 0.66, hill.y);
	if (stone > 0.02) {
		vec3 c = stuff(which[5], side_of(at, hill), far, 0.8) * tint[5];
		if (streaks > 0.0) {
			c = mix(c, stuff(which[7], side_of(at, hill), far, 0.8) * tint[7], smoothstep(0.44, 0.56, m.a + bite * 0.3));
		}
		col = mix(col, c, smoothstep(0.46, 0.54, stone - bite * 1.4 * min(stone * 6.0, 1.0)));
	}
	col = mix(col, vec3(0.60), plain);

	// ------------------------------------------------ light
	float free = sun_free(at, high * HIGH);
	if (free > 0.0 && far < 60.0 && salty > 0.0 && sun_to.y > 0.0) {      // the ridges' own small shade
		vec2 d = sun_to.xz / max(sun_to.y, 0.07);
		float s = 0.0;
		for (int i = 1; i <= 3; i++) {
			float up = 0.012 * float(i * i) * 0.55;
			s = max(s, crust_at(at.xz + d * up, far, look).r * HIGH - high * HIGH - up);
		}
		free *= 1.0 - 0.80 * (1.0 - worn) * smoothstep(0.002, 0.012, s) * salty * smoothstep(60.0, 30.0, far);
	}
	vec3 light = from_sky(face) * mix(0.30, 1.0, f.b) + from_sun(face, free) + from_fire(at, face);

	// ------------------------------------------------ the water on it
	float depth = (m.r - 1.0 + wet) * SPREADS - high * HIGH - at.y - max(m.g - 0.2, 0.0) * 0.2;
	if (at.y < -0.04 && max(abs(at.x), abs(at.z)) > 256.0) {      // on the big map the ground may fall away beyond the flat: that is a slope, not a sea
		depth = -1.0;
	}
	float damp = smoothstep(-0.028, 0.0, depth);
	float water = max(smoothstep(0.0, 0.0025 + far * 0.00004, depth), brine);
	col *= mix(vec3(1.0), vec3(0.80, 0.83, 0.85), damp);
	col *= light;
	if (sparkle > 0.0 && far < 40.0 && water < 0.5) {              // single grains that throw the sun into the eye, never bigger than a dot
		vec2 cell = floor(at.xz * exp2(floor(log2(420.0 / far))));
		vec3 lean = normalize(face + vec3(cast(cell + 97.0) + cast(cell + 211.0) - 1.0, 0.25, cast(cell + 341.0) + cast(cell + 463.0) - 1.0) * 1.25);
		float hit = pow(max(dot(reflect(look, lean), sun_to), 0.0), 90.0);
		col += sun_light * step(0.55, hit) * sparkle * free * smoothstep(40.0, 12.0, far) * step(0.84, cast(cell + 577.0)) * salty;
	}
	float graze = 1.0 - clamp(-look.y, 0.0, 1.0);
	float shivers = 0.0;
	if (heat > 0.0 && far > 200.0) {
		float around = atan(look.z, look.x);
		shivers = heat * smoothstep(0.46, 0.54, smoothstep(330.0, 1050.0, far) + (textureLod(drifting, vec2(around * 5.0, TIME * 0.06 + far * 0.0006), 0.0).r - 0.5) * 0.7) * salty;
	}
	if (water > 0.0 || shivers > 0.0 || damp > 0.0) {
		vec2 push = vec2(0.0);
		float seen = 0.0;
		if (water > 0.0) {
			for (int i = 0; i < 12; i++) {
				if (rings[i].w > 0.0) {
					vec2 o = at.xz - rings[i].xy;
					float d = length(o);
					float x = d - rings[i].z * 0.62;
					if (abs(x) < 0.42) {
						float s = sin(x * 42.0) * exp(-x * x * 34.0) * rings[i].w * exp(-rings[i].z * 0.75);
						push += o / (d + 0.02) * s * 0.16;
						seen += s;
					}
				}
			}
			if (breeze > 0.0) {
				vec2 q = at.xz - TIME * vec2(0.55, 0.22);
				float puff = smoothstep(0.50, 0.66, textureLod(drifting, at.xz * 0.009 - TIME * vec2(0.010, 0.004), 0.0).r + breeze * 0.3 - 0.12);
				vec3 g1 = texture(grit, q * 0.23).rgb;
				vec3 g2 = texture(grit, q.yx * 0.071 + 0.3).rgb;
				push += (vec2(g1.r, g2.g) - vec2(g1.g, g2.r) + (vec2(g1.b, g2.b) - 0.25) * 0.5) * 0.35 * puff * breeze;
			}
		}
		vec3 shine = mirrored_in(look, far, push);
		float much = mix(0.07, 0.985, pow(graze, mix(2.9, 1.7, smoothstep(0.55, 1.2, wet))));      // a real mirror only where the water is deep enough to lie smooth
		vec3 under = mix(col * exp(-max(depth, 0.0) * vec3(2.6, 1.3, 1.1)), deep_col, brine);
		vec3 wet_col = mix(under, shine, much) + sun_light * max(seen, 0.0) * 0.10 * free;
		col = mix(col, mix(col, shine, 0.55 * pow(graze, 7.0)), damp);
		col = mix(col, wet_col, water);
		col = mix(col, shine, shivers * 0.94);
	}
	ALBEDO = through_air(col, at, eye);
}
