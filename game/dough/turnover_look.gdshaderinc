// How something wrapped in dough looks, closed (turnover.gdshader) and while it is being closed (turnover_open.gdshader, with OPEN)
#include "res://cooking/browning.gdshaderinc"
#include "res://cooking/crust.gdshaderinc"
#include "res://dough/dough.gdshaderinc"
#include "res://dough/turnover_form.gdshaderinc"

uniform sampler2D paint : source_color, filter_nearest, repeat_enable;
uniform float seed = 0.0;
uniform float kneaded = 1.0;
uniform float puff = 0.0;
uniform vec4 speck_0 = vec4(0.0);
uniform vec4 speck_1 = vec4(0.0);
uniform float coarse_0 = 46.0;
uniform float coarse_1 = 46.0;
uniform vec4 fill_0 = vec4(0.0);        // what is in it: colours (linear), a: from here on, as a share of it, the next one begins
uniform vec4 fill_1 = vec4(0.0);
uniform vec4 fill_2 = vec4(0.0);
uniform vec4 fill_3 = vec4(0.0);
uniform float coarse = 0.006;           // so large are its pieces, metres
uniform vec3 middle = vec3(0.0);
uniform float cooked = 0.0;
uniform float over = 0.0;
uniform float wet = 0.0;
uniform bool seared = false;
uniform mat3 sides = mat3(1.0);
uniform vec3 brown_to = vec3(0.0);
uniform vec3 brown_from = vec3(0.0);
uniform vec4 blade = vec4(0.0);
uniform vec4 edge = vec4(0.0);
uniform float gape = 0.0;
uniform float gape_most = 0.004;
uniform vec4 mark = vec4(0.0);
uniform float lit = 0.0;
uniform vec3 warmth = vec3(0.42, 0.25, 0.11);
varying vec3 place;
varying vec3 way;
varying float bump;
#ifdef OPEN
uniform float shut = 0.0;               // 0 it lies there as a sheet .. 1 closed
uniform float rolled_to = -9.0;         // of a flat sheet: up to here it is rolled up already
uniform vec4 spread_on = vec4(0.0);     // what was spread on it, a: how much
varying vec3 flat_at;
varying vec3 seen_at;
#endif

float lumps(vec3 p) {
	p = p * mix(170.0, 90.0, smoothstep(0.02, 0.08, size.x)) + seed;
	return sin(p.x + 1.3 * sin(p.z * 0.8)) * sin(p.z * 0.7 + sin(p.y * 1.4 + 1.0)) * cos(p.y * 1.2 + seed);
}

void vertex() {
	place = VERTEX + middle;
	way = NORMAL;
	bump = lumps(place);
	float small = min(size.x, size.z);
	vec3 mid = vec3(0.0, size.y * 0.35, 0.0);
	float swell = cooked * (0.03 + 0.20 * puff) + over * 0.06;
	VERTEX += (place - mid) * swell;                            // every point of a cut edge moves the same way on both sides
	float flat_ = as_ == 3 ? 0.35 : 1.0;
	VERTEX += normalize(place - mid + 1e-5) * bump * flat_ * small * mix(0.012, 0.030, max(cooked * 0.5, over));
	if (gape != 0.0) {
		float up = max(dot(place, edge.xyz) - edge.w, 0.0);
		VERTEX += blade.xyz * min(up * gape, gape_most);
	}
#ifdef OPEN
	vec3 o = CUSTOM0.xyz;
	flat_at = o;
	if (as_ == 0) {                                               // one half stays, the other comes over it, its edge first
		if (CUSTOM0.w > 0.5) {
			float fold = -0.45 * size.z;
			float v = fold - o.z;
			float a = 3.14159 * smoothstep(0.0, 1.0, shut * 1.35 - 0.35 * (1.0 - v / size.z));
			vec3 q = vec3(o.x, v * sin(a) + wall, fold - v * cos(a));
			VERTEX = mix(q + vec3(0.0, VERTEX.y * shut, 0.0), VERTEX, smoothstep(0.80, 1.0, shut));
		} else {
			VERTEX = vec3(mix(o.x, VERTEX.x, shut), mix(wall, VERTEX.y, smoothstep(0.5, 1.0, shut)), mix(o.z, VERTEX.z, shut));
		}
	} else {                                                      // all of its edge comes up and together
		float s = smoothstep(0.0, 1.0, shut * 1.25 - 0.25 * (1.0 - CUSTOM0.w));
		vec3 q = mix(o + vec3(0.0, wall, 0.0), VERTEX, s);
		q.xz += normalize(o.xz + 1e-5) * sin(s * 3.14159) * CUSTOM0.w * size.x * 0.30;
		q.y += sin(s * 3.14159) * CUSTOM0.w * size.y * 0.18;
		VERTEX = q;
	}
	seen_at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
}

// the picture laid on from three sides
vec4 laid(vec3 p, vec3 n, float big) {
	vec3 a = abs(n);
	vec2 q = a.y > max(a.x, a.z) ? p.xz : a.x > a.z ? p.zy : p.xy;
	return texture(paint, q * big + seed * 0.37);
}

// the pieces of what is in it, packed close. a: how near the middle of its piece
vec4 filling(vec3 p, vec3 up) {
	vec3 q = p / coarse + seed * 3.0;
	vec2 one = crust_crumbs(q * vec3(1.0, 1.25, 1.0));
	float k = one.y;
	vec3 c = k < fill_0.a ? fill_0.rgb : k < fill_1.a ? fill_1.rgb : k < fill_2.a ? fill_2.rgb : fill_3.rgb;
	float tone = fract(k * 17.3);
	return vec4(c * (0.80 + 0.34 * tone) * mix(0.68, 1.06, smoothstep(0.05, 0.40, one.x)), one.x);
}

// all of it mixed
vec3 mixed_fill() {
	vec3 c = fill_0.rgb * min(fill_0.a, 1.0);
	c += fill_1.rgb * max(min(fill_1.a, 1.0) - min(fill_0.a, 1.0), 0.0);
	c += fill_2.rgb * max(min(fill_2.a, 1.0) - min(fill_1.a, 1.0), 0.0);
	return c + fill_3.rgb * max(1.0 - min(fill_2.a, 1.0), 0.0);
}

void fragment() {
	bool cut = UV.x < -0.5;
	vec3 n = normalize(way);
#ifdef OPEN
	if (flat_at.z < rolled_to) {
		discard;
	}
	NORMAL = normalize(cross(dFdx(seen_at), dFdy(seen_at)));
	n = vec3(0.0, 1.0, 0.0);
#endif
#ifdef OPEN
	vec3 on = flat_at;
#else
	vec3 on = place;
#endif
	vec4 p = laid(on, n, 7.0);
	vec4 fine = laid(on.zxy, n.zxy, 16.0);
	float grain = clamp(0.5 + (p.a - 0.5) * 0.9 + (fine.a - 0.5) * 0.9, 0.0, 1.0);
	vec3 raw = dough_skin(p, kneaded, 0.30, 0.6);
	vec3 boiled = vec3(0.86, 0.72, 0.475) * (0.92 + 0.13 * grain);
	bool full = fill_0.a > 0.0;
	float shine = max(wet * 0.8, 0.28 * cooked * (1.0 - over));
	vec3 c;
	float layer;
	float deep = deep_in(place, layer);
	if (as_ == 4) {                                                // no dough round it: the same mass outside and inside, with its pieces in it
		vec4 f = filling(place, n);
		float smooth_ = 1.0 - smoothstep(0.0022, 0.0050, coarse);
		vec3 mass_ = mixed_fill() * (0.92 + 0.14 * grain) * (0.86 + 0.22 * crust_noise(place * 260.0 + seed));
		float other = clamp(length(f.rgb - mass_) * 2.6, 0.0, 1.0);      // herbs in a pale mix stand out, more of the same doesn't
		c = mix(mass_, f.rgb, mix(0.62, mix(0.25, 0.85, other), smooth_) * smoothstep(0.06, 0.30, f.a));
		c *= 1.0 - (cut ? 0.10 : 0.30) * (1.0 - smooth_) * smoothstep(0.16, 0.02, f.a);      // small gaps between them
		c *= (cut ? 1.16 : 1.0) * (0.95 + 0.12 * clamp(bump, -1.0, 1.0));
		c = mix(c, c * vec3(0.62, 0.56, 0.52), over * 0.7);
		shine = max(wet * 0.8, 0.30 * (1.0 - cooked * 0.5) * (1.0 - over));
		if (!cut && seared) {
			vec3 q = n * sides;
			vec3 much = q * q;
			float b = dot(much, mix(brown_from, brown_to, step(vec3(0.0), q)));
			b *= 1.0 + 0.30 * (f.a - 0.35) * (1.0 - smooth_) + 0.12 * clamp(bump, -1.0, 1.0);
			c = browned(c, b, grain);
			shine = max(shine * (1.0 - smoothstep(0.05, 0.4, b)), glaze(b, wet) * 0.6);
		}
		if (!cut && breaded.a > 0.0) {
			vec3 bump_;
			float gleams_;
			vec3 q = n * sides;
			float b = seared ? dot(q * q, mix(brown_from, brown_to, step(vec3(0.0), q))) : 0.0;
			vec4 crust_ = crust_look(place, b, bump_, gleams_);
			c = mix(c, crust_.rgb, crust_.a);
			shine = mix(shine, gleams_, crust_.a);
		}
	} else if (cut) {
		vec3 crumb = mix(vec3(0.60, 0.49, 0.32), vec3(0.79, 0.70, 0.53), cooked) * (0.78 + 0.38 * fine.a);
		crumb *= 1.0 - 0.35 * step(0.68, fine.a) * cooked * (0.35 + 0.65 * puff);
		float skin_ = wall * (1.0 + 0.9 * puff * cooked) * (0.9 + 0.3 * p.a);
		c = crumb;
		shine = wet * 0.4;
		if (full && deep > skin_ && layer < 0.5) {
			vec4 f = filling(place, n);
			float there = as_ == 2 && turns > 1.3 ? smoothstep(0.10, 0.24, f.a) : 1.0;      // between the turns of a roll the dough touches itself wherever no piece is
			c = mix(c * 0.86, f.rgb * mix(0.86, 1.0, smoothstep(skin_, skin_ * 2.0, deep)), there);
			shine = 0.35 * smoothstep(0.2, 0.6, f.a) * there;
		}
	} else {
		c = mix(raw, boiled, smoothstep(0.1, 0.95, cooked));
		c = mix(c, vec3(0.80, 0.74, 0.61) * (0.72 + 0.46 * fine.a), over * 0.8);
		if (full) {                                                // a thin dough lets one guess what is in it
			float thin = (1.0 - smoothstep(0.0012, 0.0042, wall)) * smoothstep(0.1, 0.9, cooked) * (1.0 - puff);
			vec3 mid = fill_0.rgb * 0.5 + fill_1.rgb * 0.5 * step(fill_0.a, 0.99) + fill_0.rgb * 0.5 * step(0.99, fill_0.a);
			c = mix(c, c * mix(vec3(0.6), mid * 1.9, 0.6), thin * 0.42 * smoothstep(0.35, 0.75, crust_noise(place / coarse * 0.6 + seed)));
		}
		vec2 q2 = place.xz * 5.0 + place.y * 3.0 + seed;
		if (speck_0.a > 0.0) {
			c = mix(c, speck_0.rgb * 0.85, bits(q2, speck_0.a, 0.0, coarse_0) * 0.9);
		}
		if (speck_1.a > 0.0) {
			c = mix(c, speck_1.rgb * 0.85, bits(q2, speck_1.a, 17.3, coarse_1) * 0.9);
		}
		c *= 0.94 + 0.10 * clamp(bump, -1.0, 1.0);
		float shade = 1.0;
		float ridge = 0.0;
		if (as_ == 0) {                                            // the edge was pressed together, pleat by pleat
			vec2 q = vec2(place.x / size.x, place.z / size.z + 0.45);
			float e = (1.0 - length(q)) * size.z;
			float there = smoothstep(seam * 1.7, seam * 0.9, e);
			ridge = cos(folds * atan(q.y, q.x)) * there;
			shade = 1.0 - 0.30 * there * smoothstep(0.1, -0.9, ridge) - 0.16 * smoothstep(seam * 0.5, seam, e) * smoothstep(seam * 1.6, seam, e);
		} else if (as_ == 1) {
			float y = place.y / size.y;
			float there = smoothstep(0.30, 0.62, y);
			ridge = -cos(folds * atan(place.z, place.x) + y / 0.93 * 2.0) * there;
			shade = 1.0 - 0.34 * there * smoothstep(0.2, -1.0, ridge) - 0.25 * smoothstep(0.78, 0.90, y) * smoothstep(1.0, 0.92, y);
		} else if (as_ == 2) {
			shade = 1.0 - 0.30 * smoothstep(0.0012, 0.0003, abs(place.z - size.z * 0.55 - 0.0015 * sin(place.x * 60.0 + seed))) * step(0.0, n.y);      // the last edge lies on it
		}
#ifdef OPEN
		shade = mix(1.0, shade, smoothstep(0.75, 1.0, shut));
		if (!FRONT_FACING) {                                       // its inside, with what was spread on it
			c = mix(raw, spread_on.rgb * (0.8 + 0.4 * p.a), spread_on.a * smoothstep(0.35, 0.6, crust_noise(on * 90.0) + spread_on.a * 0.4));
		}
#endif
		c *= mix(vec3(0.50, 0.36, 0.23), vec3(1.0), shade);
		if (seared) {
			vec3 q = n * sides;
			vec3 much = q * q;
			float b = dot(much, mix(brown_from, brown_to, step(vec3(0.0), q)));
			b *= 1.0 + 0.22 * ridge + 0.12 * clamp(bump, -1.0, 1.0);      // what stands out browns first
			float blister = smoothstep(0.60, 0.92, crust_crumbs(place * 170.0 + seed).x) * smoothstep(0.08, 0.3, b) * 0.18;
			c = mix(c, vec3(0.80, 0.72, 0.56) * (0.84 + 0.22 * fine.a) * mix(vec3(0.50, 0.36, 0.23), vec3(1.0), shade), smoothstep(0.02, 0.25, b) * 0.7);      // dry heat takes the glassy yellow away
			c = browned(c, b + blister * b, grain);
			shine = max(shine * (1.0 - smoothstep(0.05, 0.4, b)), glaze(b, wet) * 0.5);
			if (breaded.a > 0.0) {
				vec3 bump_;
				float gleams_;
				vec4 crust_ = crust_look(place, b, bump_, gleams_);
				c = mix(c, crust_.rgb, crust_.a);
				shine = mix(shine, gleams_, crust_.a);
			}
		} else if (breaded.a > 0.0) {
			vec3 bump_;
			float gleams_;
			vec4 crust_ = crust_look(place, 0.0, bump_, gleams_);
			c = mix(c, crust_.rgb, crust_.a);
			shine = mix(shine, gleams_, crust_.a);
		}
	}
	if (dot(mark.xyz, mark.xyz) > 0.1) {
		float off = dot(place, mark.xyz) - mark.w;
		c = mix(c, vec3(1.0, 0.90, 0.68), (1.0 - smoothstep(0.75, 1.35, abs(off) / max(fwidth(off), 0.0002))) * 0.8);
	}
	ALBEDO = c * (1.0 - 0.15 * wet) * (1.0 + 0.18 * lit);
	SPECULAR = 0.12 + 0.5 * shine;
	ROUGHNESS = mix(0.62, 0.32, clamp(shine, 0.0, 1.0));
	IRRADIANCE = vec4(warmth, 1.0);
}
