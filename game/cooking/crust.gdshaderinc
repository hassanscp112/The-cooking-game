// What sticks to the outside of food: flour, batter, crumbs, sesame, yogurt. One look for all of it, see cooking/crusts.gd
// breaded: its colour (linear), a: how much of the food it hides. breaded_as: x how rough, y how wet, z how brown the food was when it came on
// Needs browned() from browning.gdshaderinc.
uniform vec4 breaded = vec4(0.0);
uniform vec3 breaded_as = vec3(0.0);

float crust_hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.55);
}

float crust_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(crust_hash(i), crust_hash(i + vec3(1, 0, 0)), f.x), mix(crust_hash(i + vec3(0, 1, 0)), crust_hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(crust_hash(i + vec3(0, 0, 1)), crust_hash(i + vec3(1, 0, 1)), f.x), mix(crust_hash(i + vec3(0, 1, 1)), crust_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Crumbs, one beside the other: x how near the middle of its crumb a place is, y a number of its own
vec2 crust_crumbs(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float near = 9.0;
	float own = 0.0;
	for (int k = 0; k < 8; k++) {                              // the eight cells it can lie in
		vec3 o = vec3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1));
		vec3 cell = i + o * (step(0.5, f) * 2.0 - 1.0);
		float h = crust_hash(cell);
		vec3 at_ = cell + 0.5 + 0.55 * (vec3(h, fract(h * 57.3), fract(h * 91.7)) - 0.5);
		float d = dot(p - at_, p - at_);
		own = d < near ? fract(h * 33.1) : own;
		near = min(near, d);
	}
	return vec2(1.0 - clamp(sqrt(near) * 1.35, 0.0, 1.0), own);
}

// at: a place on the food, in metres. b: how brown this side is. Gives its colour, a: how much of it is there. bump: which way it is uneven, in the food's space
vec4 crust_look(vec3 at, float b, out vec3 bump, out float gleams) {
	vec3 q = floor(at * 1000.0) / 1000.0;
	float lumps = crust_noise(q * 170.0);                      // batter runs into soft lumps and folds
	vec2 one = vec2(crust_noise(at * 420.0));
	if (breaded_as.x > 0.4) {                                  // large and small ones, so that it never looks like scales
		vec2 small = crust_crumbs(at.yzx * 520.0);
		one = crust_crumbs(at * 270.0);
		one = mix(one, small, step(0.52, crust_noise(at * 210.0 + 7.0)));
	}
	float fine = breaded_as.x > 0.4 ? one.x * 0.62 + one.y * 0.38 : one.x;
	float crumb = mix(lumps * 0.75 + fine * 0.25, fine * 0.80 + lumps * 0.20, breaded_as.x);
	float there = smoothstep(0.0, 0.30, breaded.a * 1.30 - (1.0 - crumb) * mix(0.45, 0.80, breaded_as.x) * (1.15 - breaded.a * 0.55));
	float fresh = max(b - breaded_as.z, 0.0);
	float blister = smoothstep(0.62, 0.90, crust_crumbs(at * 150.0).x) * (1.0 - smoothstep(0.25, 0.5, breaded_as.x)) * (1.0 - breaded_as.y);      // batter that has set has bubbles and ragged ridges
	vec3 c = breaded.rgb * mix(0.74 + 0.44 * lumps + 0.16 * blister, 0.50 + 0.85 * fine, smoothstep(0.35, 1.0, breaded_as.x));
	c = mix(vec3(dot(c, vec3(0.35, 0.50, 0.15))) * vec3(1.10, 1.0, 0.82), c, 0.42) * 1.30;      // by lantern light everything is orange enough
	c *= mix(1.0, 0.86, breaded_as.y);
	float uneven = (crumb - 0.5) * mix(0.32, 0.50, breaded_as.x) + 0.10 * blister + 0.20 * (crust_noise(q * 48.0) - 0.5);
	c = browned(c, fresh * 1.10 + uneven * smoothstep(0.03, 0.30, fresh), mix(lumps * 0.7 + fine * 0.3, fine, breaded_as.x));
	c *= mix(1.0, 0.62 + 0.55 * crumb, smoothstep(0.05, 0.35, fresh));      // it stands up, and what lies deeper is in the shade
	const float e = 0.0011;
	float f_ = mix(170.0, 300.0, step(0.4, breaded_as.x));
	float n_ = crust_noise(at * f_);
	bump = (vec3(n_) - vec3(crust_noise((at + vec3(e, 0, 0)) * f_), crust_noise((at + vec3(0, e, 0)) * f_), crust_noise((at + vec3(0, 0, e)) * f_))) * mix(1.5, 1.6, breaded_as.x) * there;
	gleams = there * max(breaded_as.y * 0.8 * (1.0 - breaded_as.x), smoothstep(0.08, 0.30, fresh) * 0.55 * smoothstep(0.45, 0.75, crumb));
	return vec4(c, there);
}
