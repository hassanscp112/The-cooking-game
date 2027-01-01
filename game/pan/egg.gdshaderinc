// The shape of an open egg, the same for its white, for the part of it that is still like glass, and for the yolk's edge.
// It is a round cloth: UV.x from the middle to the edge, UV.y which way, UV2.x 1 for its top and 0 for its underside. How high it is at a place
// (egg_high, egg_low) is asked for every corner of the cloth and for every dot of the picture, so its lumps and bubbles are round from near by.
uniform vec4 ray[32];                    // how far it reaches there, how set its edge is, how far it hangs down, how brown it is
uniform float high = 0.004;              // of the white in the middle, metres
uniform float mid = 0.0;                 // how set the middle is
uniform vec2 yolk_at = vec2(0.0);
uniform vec4 yolk = vec4(0.019, 0.016, 0.0, 0.0);      // how wide, how high, how firm, how much it has run out
uniform float over = 0.0;                // 1: it lies on its yolk
uniform float beaten = 0.0;              // 1: white and yolk are one
uniform float curl = 0.0;                // a fried edge stands up a little
uniform float own = 0.0;                 // no two eggs are alike
uniform float calm = 0.0;                // 1: it lies in a sauce, where nothing blows bubbles into it and its edge stays soft

float egg_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9, 78.2)), dot(i + vec2(1, 0), vec2(12.9, 78.2)), dot(i + vec2(0, 1), vec2(12.9, 78.2)), dot(i + vec2(1, 1), vec2(12.9, 78.2)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

/// between its rays it is round, and its rim has small tongues and bays
vec4 egg_ray(float a) {
	float k = fract(a) * 32.0;
	int i = int(floor(k));
	float f = fract(k);
	float g = 1.0 - f;
	vec4 r = (ray[(i + 31) % 32] * g * g * g + ray[i % 32] * (4.0 - 6.0 * f * f + 3.0 * f * f * f)
			+ ray[(i + 1) % 32] * (4.0 - 6.0 * g * g + 3.0 * g * g * g) + ray[(i + 2) % 32] * f * f * f) / 6.0;
	vec2 w = vec2(cos(a * TAU), sin(a * TAU));
	r.x *= 1.0 + ((egg_noise(w * 3.1 + own * 17.0 + 20.0) - 0.5) * 0.16 + (egg_noise(w * 8.0 + own * 31.0 + 40.0) - 0.5) * 0.11 * smoothstep(0.2, 0.8, r.y)) * (1.0 - 0.5 * beaten);
	return r;
}

/// the thick part of the white, close around the yolk
float egg_thick(vec2 p) {
	float d = max(0.0, length(p - yolk_at) - yolk.x * 0.8) / 0.016;
	return exp(-d * d) * (1.0 - beaten) * (1.0 - yolk.w * 0.7);
}

/// how set it is there
float egg_set(float q, vec4 r, vec2 p) {
	float s = mix(mid, r.y, smoothstep(0.30, 1.0, q));
	return s - egg_thick(p) * 0.22 * (1.0 - mid) + ((egg_noise(p * 130.0 + own * 50.0) - 0.5) * 0.20 + (egg_noise(p * 330.0) - 0.5) * 0.08) * (1.0 - 0.6 * smoothstep(0.6, 1.0, mid));
}

/// stirred: yellow streaks that become more, until all of it is
float egg_mixed(vec2 p) {
	float n = egg_noise(p * 75.0 + egg_noise(p * 40.0) * 3.0);
	return smoothstep(n - 0.12, n + 0.12, beaten * 1.24 - 0.12);
}

/// where its thin skirt begins: 1 in the thick of it, 0 in the lace outside
float egg_body(float q, vec2 p) {
	float lobes = (egg_noise(p * 82.0 + own * 9.0) - 0.5) * 0.24 + (egg_noise(p * 210.0) - 0.5) * 0.10;
	return 1.0 - smoothstep(0.76 - 0.14 * calm, 0.93 + 0.05 * calm, q + lobes * (1.0 - 0.4 * calm));      // in a sauce it thins out slowly, a step there would be a grey line all round
}

/// steam under it has lifted it: a few large bubbles, each where it likes. `set_`: only what has set holds one
float egg_bubbles(vec2 p, float set_, float heat_) {
	float h = 0.0;
	for (int i = 0; i < 6; i++) {
		float s = fract(own * 7.31 + float(i) * 0.6180340);
		float a = (float(i) + 0.7 * fract(s * 13.7)) * 1.0472;
		float far = mix(0.52, 0.82, fract(s * 29.3)) * egg_ray(a / TAU).x;
		vec2 o = p - vec2(cos(a), sin(a)) * far;
		float wide = mix(0.0032, 0.0088, fract(s * 47.9) * fract(s * 47.9));
		float up = smoothstep(0.30 + 0.5 * s, 0.75 + 0.5 * s, set_) * (0.80 + 0.20 * heat_ * sin(TIME * (2.0 + 3.0 * s) + s * 40.0));
		float d = dot(o, o) / (wide * wide);
		h = max(h, wide * 0.80 * up * pow(max(0.0, 1.0 - d), 1.4) * smoothstep(0.9, 1.5, length(p - yolk_at) / max(yolk.x, 0.001)));
	}
	return h * (1.0 - calm) * (1.0 - beaten);
}

float egg_lumps(vec2 p) {
	return egg_noise(p * 88.0 + own * 23.0) * 0.55 + egg_noise(p * 190.0 + own * 11.0) * 0.30 + egg_noise(p * 420.0) * 0.15;
}

/// how high its top is over the iron. `q`: 0 in the middle .. 1 at its edge, `heat_`: 1 while it fries. `fine_`: the cloth is smoother than what the
/// light shows on it, or the ink would find folds in it
float egg_high(vec2 p, float q, vec4 r, float heat_, float fine_) {
	float set_ = smoothstep(0.35, 0.95, mix(mid, r.y, smoothstep(0.2, 0.9, q)));
	float rim = sqrt(max(0.0, 1.0 - pow(min(q, 1.0), 14.0)));                       // it ends round, not with a wall
	float raw = high * (0.30 + 0.70 * sqrt(max(0.0, 1.0 - q * q * q * q)));
	float body = mix(1.0 - smoothstep(0.66, 1.02, q), egg_body(q, p), fine_ * fine_);
	float lump = mix(0.5, egg_lumps(p), fine_);
	float firm_ = high * mix(0.16 + 0.26 * calm, 1.10 - 0.14 * calm, body) + 0.0016 * (lump - 0.45) * (0.45 + 0.75 * smoothstep(0.35, 0.75, q)) * body;
	firm_ += 0.0011 * smoothstep(0.02, 0.5, body) * smoothstep(0.98, 0.5, body) * (1.0 - 0.85 * calm);            // the thick part ends in a swollen edge
	firm_ += 0.0006 * (lump - 0.5) * (1.0 - body);
	firm_ = mix(firm_, high * 1.05 + 0.0022 * (lump - 0.45), beaten);
	float h = mix(raw, firm_, set_) * rim + 0.0034 * egg_thick(p) * rim * (1.0 - 0.6 * over);
	h += egg_bubbles(p, set_, heat_) * rim * fine_;
	h += curl * (1.0 - calm) * r.w * 0.0030 * smoothstep(0.84, 1.0, q);
	return h;
}

/// and its underside
float egg_low(vec2 p, float q, vec4 r) {
	float h = curl * (1.0 - calm) * r.w * 0.0030 * smoothstep(0.84, 1.0, q);
	float d = length(p - yolk_at) / (yolk.x * 1.35);
	h -= over * (1.0 - beaten) * yolk.y * 0.42 * smoothstep(1.0, 0.0, d);                    // lying on its yolk, that shows as a hill from above
	h -= over * (egg_lumps(p + 0.3) - 0.35) * 0.0020 * smoothstep(0.1, 0.6, q);
	return h;
}

float egg_falls(float q, vec4 r) {
	return r.z * smoothstep(0.40, 1.0, q) * (0.6 + 0.4 * q);
}

vec3 egg_top(float q, float a) {
	vec4 r = egg_ray(a);
	vec2 p = vec2(cos(a * TAU), sin(a * TAU)) * q * r.x;
	return vec3(p.x, egg_high(p, q, r, 0.0, 0.45) - egg_falls(q, r), p.y);
}

vec3 egg_under(float q, float a) {
	vec4 r = egg_ray(a);
	vec2 p = vec2(cos(a * TAU), sin(a * TAU)) * q * r.x;
	return vec3(p.x, egg_low(p, q, r) - egg_falls(q, r), p.y);
}

/// which way its top looks there, for one dot of the picture
vec3 egg_slope(vec2 p, float top_, float heat_) {
	const float STEP_ = 0.00055;
	vec3 h;
	for (int i = 0; i < 3; i++) {
		vec2 o = p + vec2(i == 1 ? STEP_ : 0.0, i == 2 ? STEP_ : 0.0);
		vec4 r = egg_ray(atan(o.y, o.x) / TAU + 1.0);
		float q = length(o) / max(r.x, 0.001);
		h[i] = (top_ > 0.5 ? egg_high(o, q, r, heat_, 1.0) : egg_low(o, q, r)) - egg_falls(q, r);
	}
	return normalize(vec3(h.x - h.y, STEP_, h.x - h.z)) * (top_ > 0.5 ? 1.0 : -1.0);
}

/// what the white is like there, before it gets brown. `c`: its colour, and how much one sees of it over what lies below
vec4 egg_white_at(vec2 p, float q, float h, float done, vec3 below) {
	float lump = egg_lumps(p);
	vec3 c = mix(vec3(0.66, 0.645, 0.57), vec3(0.90, 0.885, 0.825), smoothstep(0.35, 0.95, done));
	c *= 0.96 + 0.07 * smoothstep(0.30, 0.62, lump);                               // the hollows between its lumps
	c = mix(c, c * vec3(0.97, 0.97, 0.80), 0.55 * egg_thick(p));                          // near the yolk it is a little green and gold
	float seen = mix(0.50, 1.0, smoothstep(0.0003, 0.0021, h));
	return vec4(mix(below, c, seen), seen);
}
