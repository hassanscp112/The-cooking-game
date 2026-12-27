// What dough looks like, the same for a finished lump (dough.gdshader) and for the crumbs in the trough (batch.gdshader): one turns into the other.
const vec3 FLOUR = vec3(0.80, 0.755, 0.66);
const vec3 SMOOTH = vec3(0.755, 0.655, 0.490);          // worked dough: one even, warm cream, clearly paler than any wood it lies on

// p: its picture, alpha is how high its lumps stand. up: how much it faces the sky
vec3 dough_skin(vec4 p, float kneaded, float flour, float up) {
	float rough = 1.0 - kneaded;
	vec3 c = p.rgb;
	c = mix(c, SMOOTH * (0.85 + 0.36 * dot(c, vec3(0.333))), 0.35 + 0.60 * kneaded);
	c *= 1.0 - 0.30 * rough * (1.0 - smoothstep(0.10, 0.55, p.a));                                  // clefts between the lumps
	float veil = mix(smoothstep(0.50, 0.72, p.a), 0.40 + 0.30 * smoothstep(0.35, 0.80, p.a), 0.85 * kneaded);      // on lumps it sits in patches, on a smooth skin as one thin veil
	return mix(c, FLOUR, flour * veil * (0.35 + 0.35 * up));
}

// Under a roof the light comes from everywhere alike, and a round thing looks flat. So the sides of dough, and what of it looks down, are a bit darker.
// up: how much that place looks to the sky, -1..1
vec3 rounded(float up) {
	return mix(vec3(0.45, 0.39, 0.34), vec3(1.0), pow(clamp((up + 0.45) / 1.43, 0.0, 1.0), 1.7));
}

// single bits of something, some 5 mm apart: 1 on one of them
float bits(vec2 at, float many, float seed, float fine) {
	vec2 g = at * fine + seed;
	vec2 c = floor(g);
	vec3 r = fract(sin(vec3(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)), dot(c, vec2(419.2, 371.9))) + seed) * 43758.5453);
	vec2 d = fract(g) - 0.28 - 0.44 * r.xy;
	d = vec2(d.x * cos(r.z * 6.0) - d.y * sin(r.z * 6.0), d.x * sin(r.z * 6.0) + d.y * cos(r.z * 6.0)) * vec2(1.0, 1.7);
	return step(fract(r.z * 7.3), many) * smoothstep(0.26, 0.17, length(d));
}
