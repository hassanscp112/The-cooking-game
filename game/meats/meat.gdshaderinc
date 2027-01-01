// What lies in a piece of meat, for every place in it: bone, fat, lean, and how deep it is. So a cut is right whichever way it goes, and heat goes
// into it from outside. The numbers come from tools/art/meats.py (`_deep.png`), the same sums as there make the fine lines of fat.
uniform sampler2D deep : filter_linear, repeat_disable;
uniform vec3 deep_from;
uniform float deep_cell;
uniform vec3 deep_size;                 // cells
uniform vec3 deep_sheet;                // dots of the picture, and how many layers lie side by side
uniform vec3 deep_reach;                    // what the largest number means, metres: bone, fat, depth
uniform float deepest;
uniform mat3 fibre_axes;                    // two ways across its fibres, and along them
uniform float marbled;
uniform float lines_apart;
uniform float bundle_thick;
uniform float marrow;
uniform float fibrous = 1.0;            // how clearly one sees its fibres
uniform vec3 inner_dark : source_color;
uniform vec3 inner_light : source_color;
uniform float rosy;
uniform float minced;
uniform float skinned;
uniform vec3 lean_dark : source_color;
uniform vec3 lean_light : source_color;
uniform vec3 white_dark : source_color;
uniform vec3 white_light : source_color;
uniform vec3 gold_dark : source_color;
uniform vec3 gold_light : source_color;
uniform float had = 0.0;                // so done it was when it was whole for the last time: from its own skin inwards
uniform float even = 0.0;               // and when this piece was cut: all through
uniform bool uncut = true;
uniform vec3 own_mid = vec3(0.0);       // the box round this piece, in the whole
uniform vec3 own_half = vec3(1.0);
uniform mat3 own_way = mat3(1.0);

vec4 deep_at(vec3 p) {
	vec3 q = clamp((p - deep_from) / deep_cell, vec3(0.0), deep_size - 1.0);
	float k = min(floor(q.z), deep_size.z - 2.0);
	vec2 a = vec2(mod(k, deep_sheet.z), floor(k / deep_sheet.z)) * deep_size.xy + q.xy + 0.5;
	float m = k + 1.0;
	vec2 b = vec2(mod(m, deep_sheet.z), floor(m / deep_sheet.z)) * deep_size.xy + q.xy + 0.5;
	vec4 v = mix(textureLod(deep, a / deep_sheet.xy, 0.0), textureLod(deep, b / deep_sheet.xy, 0.0), q.z - k);
	return vec4((v.r * 2.0 - 1.0) * deep_reach.x, (v.g * 2.0 - 1.0) * deep_reach.y, v.b, v.a * deep_reach.z);
}

float hash3(vec3 q) {
	return fract(sin(dot(q, vec3(12.989, 78.233, 37.719))) * 43758.55);
}

float soft_noise(vec3 q) {
	vec3 i = floor(q);
	vec3 f = smoothstep(0.0, 1.0, q - i);
	float o = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 c = vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2));
		vec3 w = mix(1.0 - f, f, c);
		o += hash3(i + c) * w.x * w.y * w.z;
	}
	return o;
}

// fine lines of fat in the lean. They lie in layers, so no two ever meet
float marble(vec3 g) {
	float s = 78.125;                   // centimetres, life-size: as in meats_kit.py
	vec3 q = g * s;
	float t = lines_apart * s;
	float x = q.y / t + 0.34 * sin(q.x * 0.95 + 0.8 * sin(q.z * 0.45)) + 0.17 * sin(q.x * 2.3 + q.y * 0.9 + q.z * 0.30 + 1.0) + 0.045 * sin(q.x * 6.1 - q.y * 2.3 + 2.0);
	float k = floor(x);
	float off = abs(x - k - 0.5) * t * 0.85;
	float gate = sin(q.x * 1.9 + k * 2.4 + 0.7 * sin(q.z * 0.7)) + 0.55 * sin(q.x * 4.3 + k * 4.1 + q.z * 0.5) + 0.35 * sin(q.z * 1.3 + k * 1.7);
	float thick = 0.075 * marbled * clamp(gate * 0.9 + 0.15, 0.0, 1.0);
	return smoothstep(thick + 0.018, thick - 0.018, off) * smoothstep(0.004, 0.02, thick);
}

// the ends of its fibres: how near the edge of a bundle, and which one it is
vec2 bundles(vec3 g) {
	vec2 w = g.xy + 0.0022 * vec2(sin(g.y * 105.0 + g.z * 34.0), sin(g.x * 90.0 + g.z * 27.0)) + 0.0005 * sin(g.yx * 430.0 + g.z * 60.0);
	w = vec2(w.x + 0.35 * w.y, w.y - 0.35 * w.x) / vec2(bundle_thick * 2.1, bundle_thick * 0.9);
	vec2 base = floor(w);
	float a = 9.0;
	float b = 9.0;
	float one = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 c = base + vec2(float(i % 3), float(i / 3)) - 1.0;
		vec2 h = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.55);
		float d = length(c + 0.15 + 0.7 * h - w);
		if (d < a) {
			b = a;
			a = d;
			one = h.x;
		} else if (d < b) {
			b = d;
		}
	}
	return vec2(1.0 - smoothstep(0.04, 0.26, b - a), one);
}

// how done it is at this place, 0 to 1, and how far in it is, 0 to 1
vec2 doneness(vec3 p, float d, float cooked_, float over_) {
	float x = clamp(d / deepest, 0.0, 1.0);
	float rough = 0.05 * (sin(p.x * 310.0 + p.z * 90.0) + sin(p.z * 270.0 - p.y * 220.0));
	float k = smoothstep(0.0, 0.36, (uncut ? cooked_ : had) * 1.36 - x + rough * 2.0 * x);
	k *= step(0.001, uncut ? cooked_ : had);
	float y = x;
	if (!uncut) {
		vec3 e = own_half - abs((p - own_mid) * own_way);
		y = clamp(min(e.x, min(e.y, e.z)) / max(min(own_half.x, min(own_half.y, own_half.z)), 0.003), 0.0, 1.0);
		y *= d > 0.0 ? 0.35 : 0.0;      // whatever one sees of it had the fire on it: a cut side is done a little later in its middle, its skin everywhere
		float more = clamp((cooked_ - had) / max(1.0 - had, 0.02), 0.0, 1.0);
		k = max(k, smoothstep(0.0, 0.36, more * 1.36 - y + rough * 2.0 * y) * step(0.001, more));
		y = mix(y, x, step(0.5, had));
	}
	k = max(k, even);
	return vec2(k * (1.0 - rosy * smoothstep(0.30, 0.75, y) * clamp(1.0 - over_ * 2.0, 0.0, 1.0)), y);
}

// `n`: which way this face looks, in the food. `shine`: how wet it is. `thin`: how far under its own skin, for the line of crust round a slice
vec3 meat_look(vec3 p, vec3 n, vec2 uv, float cooked_, float over_, inout float shine_, out float thin) {
	bool cut = uv.x < -0.5;
	vec3 q = p - n * 0.0005;
#ifdef DICED
	q = (floor(p * 900.0) + 0.5) / 900.0;
#else
	if (cut) {                          // square dots on every cut face, however it lies
		vec3 a = normalize(cross(n, abs(n.y) < 0.8 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 b = cross(n, a);
		vec2 o = vec2(dot(p, a), dot(p, b)) * 1000.0;
		o = (floor(o) + 0.5 - o) / 1000.0;
		q = p + a * o.x + b * o.y;
	}
#endif
	vec4 d = deep_at(q);
	thin = cut ? d.a : 0.0;
	vec3 g = q * fibre_axes;
	float fat = 1.0 - smoothstep(-0.0003, 0.0003, d.g);
	float hard = 1.0 - smoothstep(-0.0003, 0.0003, d.r);
	vec2 b = bundles(g);
	float speck = hash3(floor(q * 1000.0));
	float cloud = 0.5 + 0.25 * sin(q.x * 150.0 + 1.5 * sin(q.z * 110.0)) + 0.25 * sin(q.y * 170.0 + q.z * 90.0);
	float tone = clamp(d.b + (0.26 * (b.y - 0.5) - 0.20 * b.x) * fibrous + 0.16 * (speck - 0.5), 0.0, 1.0);
	vec3 white = mix(white_dark, white_light, 0.30 + 0.35 * speck + 0.35 * cloud);
	float line = marble(g) * (1.0 - fat);
	vec3 raw = mix(lean_dark, lean_light, tone);
	raw = mix(raw, mix(lean_light, white, 0.75), line * 0.80);
	float lump = 0.0;
	if (minced > 0.0) {                 // grains of meat and of fat
		lump = smoothstep(0.60, 0.68, soft_noise(q * 400.0)) * minced;
		raw = mix(mix(raw, lean_dark, 0.6 * smoothstep(0.40, 0.28, soft_noise(q * 260.0 + 17.0))), white, lump * 0.62);
	}
	raw = mix(raw, white, fat);
	raw *= 1.0 - 0.16 * smoothstep(0.0012, 0.0, abs(d.g - 0.0006));
	vec3 skin_ = texture(paint, uv).rgb;
	float l = dot(skin_, vec3(0.45, 0.35, 0.20));
	if (!cut) {
		raw = skin_;
		float mine = smoothstep(0.30, 0.62, skin_.g / max(skin_.r, 0.02)) * smoothstep(0.10, 0.26, l);      // the skin's own picture knows better than the block where its white ends
		hard *= smoothstep(0.42, 0.58, skin_.g / max(skin_.r, 0.02));        // a rib close under the meat is no bare bone: red skin over it cooks like the rest
		fat = max(mine, skinned) * (1.0 - hard);
	}

	float ends_ = cut ? 0.40 + (0.55 * (b.y - 0.5) - 0.34 * b.x) * fibrous + 0.16 * (speck - 0.5) + 0.30 * (d.b - 0.5) : 0.26 + 2.2 * (l - 0.07) + 0.16 * (speck - 0.5);
	vec3 gold = mix(gold_dark, gold_light, clamp(0.25 + 0.40 * speck + 0.35 * cloud, 0.0, 1.0));
	vec3 done = mix(done_dark, done_light, clamp(ends_, 0.0, 1.0));
	done = mix(done, gold, max(fat, max(line * 0.30, lump * 0.45)));
	if (!cut && skinned > 0.0) {        // the skin keeps its own light and dark
		done = mix(gold_dark, gold_light, clamp(0.5 + 1.6 * (l - dot(white_light, vec3(0.45, 0.35, 0.20)) * 0.72) + 0.25 * (speck - 0.5), 0.0, 1.0));
	}
	vec2 k = doneness(q, cut ? d.a : 0.0, cooked_, over_);
	vec3 pink = mix(mix(raw, done, 0.34) + vec3(0.055, 0.012, 0.004), raw, fat);
	vec3 c = mix(raw, pink, smoothstep(0.02, 0.45, k.x));
	c = mix(c, done, smoothstep(0.34, 0.98, k.x));
	if (hard > 0.0) {
		float in_ = -d.r;
		vec3 ring = mix(vec3(0.58, 0.48, 0.33), vec3(0.70, 0.61, 0.45), speck);
		vec3 soft = mix(inner_dark, inner_light, smoothstep(0.35, 0.75, speck * 0.5 + cloud * 0.5));
		vec3 h = cut ? mix(ring, soft, smoothstep(marrow - 0.0004, marrow + 0.0006, in_)) : skin_;
		h *= cut ? 1.0 - 0.35 * smoothstep(0.0008, 0.0, in_) : 1.0;
		h = mix(h, h * vec3(0.84, 0.74, 0.60), (cut ? k.x : cooked_) * 0.8);
		c = mix(c, h, hard);
		shine_ *= 1.0 - 0.6 * hard;
	}
	return c;
}
