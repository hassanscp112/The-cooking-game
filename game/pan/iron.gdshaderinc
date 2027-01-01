// The inside of a pan, the same for its iron and for the oil that lies on it: where the hammer hit it, and how uneven it is.
float speck(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float iron_noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(speck(i), speck(i + vec2(1.0, 0.0)), f.x), mix(speck(i + vec2(0.0, 1.0)), speck(i + vec2(1.0, 1.0)), f.x), f.y);
}

/// the dents of the hammer, soft ones that run into each other: with sharp ridges between them the pan looks paved.
/// xy: which way the iron falls there, z: 0 in the middle of one .. 1 on the ridge to the next, w: its number
vec4 dents(vec2 q) {
	q /= 0.0165;
	q += (vec2(iron_noise(q * 0.55), iron_noise(q * 0.55 + 17.0)) - 0.5) * 1.5;
	vec2 c = floor(q - 0.5);
	vec2 to = vec2(0.0);
	float all = 0.0;
	float most = 0.0;
	float which = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 o = c + vec2(float(i % 2), float(i / 2));
		float h = speck(o);
		vec2 d = o + 0.5 + (vec2(h, fract(h * 57.3)) - 0.5) * 0.6 - q;
		float near = exp(-9.0 * dot(d, d));
		to += d * near;
		all += near;
		which = near > most ? h : which;
		most = max(most, near);
	}
	all = max(all, 0.0001);
	return vec4(to / all, smoothstep(0.02, 0.36, -log(all) / 9.0), which);
}

/// it is never quite flat, so a little oil lies in it in bays and tongues and not in a circle. The same line as in pool.gd
float uneven(vec2 q) {
	return 0.00030 * sin(q.x * 41.0 + 1.3 + 1.4 * sin(q.y * 23.0)) * sin(q.y * 37.0 + 0.4) + 0.00021 * sin(q.x * 67.0 - q.y * 58.0 + 2.0) + 0.00008 * sin(q.x * 131.0 + 2.2 * sin(q.y * 87.0));
}
