// What a knife shows in a loaf: bubbles, large ones where the leaven worked well, a brown rim, and dough in the middle if it came out too early.
vec3 speck3(vec3 c) {
	return fract(sin(vec3(dot(c, vec3(127.1, 311.7, 74.7)), dot(c, vec3(269.5, 183.3, 246.1)), dot(c, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
}

// x: 1 in a bubble, y: how far down in it one looks, -1..1
vec2 bubbles(vec3 p, float size, float much) {
	vec3 g = p / size;
	vec3 c = floor(g - 0.5);
	vec2 best = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		vec3 k = c + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		vec3 h = speck3(k);
		vec3 d = (g - k - 0.22 - 0.56 * h) * vec3(0.80, 1.18, 1.0);      // they lie a little flat
		float r = 0.46 * (0.35 + 0.65 * fract(h.x * 7.7 + h.y * 3.1)) * step(fract(h.z * 9.1), much);
		float in_ = r > 0.0 ? 1.0 - smoothstep(r * 0.86, r, length(d)) : 0.0;
		if (in_ > best.x) {
			best = vec2(in_, d.y / r);
		}
	}
	return best;
}

vec3 bread_inside(vec3 p, out float shine) {
	vec3 r = round_it_at(p);
	vec3 dot_ = floor(p * 900.0) / 900.0;
	float grain = fract(sin(dot(dot_, vec3(12.99, 78.23, 37.72)) * 900.0) * 43758.55);
	float deep = (1.0 - r.x) * min(half_.x, half_.y) * r.z;                  // metres under the skin
	float doughy = 1.0 - smoothstep(-0.10, 0.06, inner * 1.12 - (1.0 - r.x));     // from the skin inwards it sets
	float airy = puff * (0.45 + 0.55 * kneaded);
	vec3 c = mix(vec3(0.80, 0.695, 0.50), vec3(0.60, 0.485, 0.33), 0.75 * (1.0 - airy)) * (0.88 + 0.16 * grain);
	vec2 fine = bubbles(dot_, 0.0030, 0.35 + 0.5 * airy);
	vec2 big = bubbles(dot_ + 0.37, mix(0.0055, 0.0125, airy), 0.62 * airy * smoothstep(0.004, 0.011, deep));
	float hole = max(fine.x * 0.45, big.x);
	float down_ = big.x > 0.3 ? big.y : fine.y;
	c = mix(c, c * mix(vec3(0.80, 0.74, 0.66), vec3(0.42, 0.34, 0.26), smoothstep(-0.7, 0.8, down_)), hole);           // light falls on the floor of a bubble
	vec3 wet_dough = vec3(0.46, 0.365, 0.225) * (0.92 + 0.10 * grain) * (1.0 - 0.30 * fine.x);
	c = mix(c, wet_dough, doughy);
	if (speck_0.a > 0.0) {
		c = mix(c, speck_0.rgb * 0.85, bits(p.xy + p.z, speck_0.a, 0.0, coarse_0 * 4.0) * 0.9);
	}
	if (speck_1.a > 0.0) {
		c = mix(c, speck_1.rgb * 0.85, bits(p.zy + p.x, speck_1.a, 17.3, coarse_1 * 4.0) * 0.9);
	}
	float b = brown_at(p.x, r.y);                                            // the crust, as thick as it is brown
	float rim = 1.0 - smoothstep(0.0010, 0.0022 + 0.0020 * smoothstep(0.2, 0.8, b), deep);
	c = browned(c, b * rim, grain);
	shine = 0.35 * doughy;
	return c;
}
