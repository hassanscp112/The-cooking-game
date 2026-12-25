// What dough looks like, the same for a finished lump (dough.gdshader) and for the crumbs in the trough (batch.gdshader): one turns into the other.
const vec3 FLOUR = vec3(0.80, 0.755, 0.66);
const vec3 SMOOTH = vec3(0.62, 0.505, 0.335);           // worked dough: one even, warm, pale colour

// p: its picture, alpha is how high its lumps stand. up: how much it faces the sky
vec3 dough_skin(vec4 p, float kneaded, float flour, float up) {
	float rough = 1.0 - kneaded;
	vec3 c = p.rgb;
	c = mix(c, SMOOTH * (0.86 + 0.30 * dot(c, vec3(0.333))), 0.25 + 0.62 * kneaded);
	c *= 1.0 - 0.30 * rough * (1.0 - smoothstep(0.10, 0.55, p.a));                                  // clefts between the lumps
	return mix(c, FLOUR, flour * smoothstep(0.50, 0.72, p.a) * (0.35 + 0.35 * up));
}

// Under a roof the light comes from everywhere alike, and a round thing looks flat. So the sides of dough, and what of it looks down, are a bit darker.
// up: how much that place looks to the sky, -1..1
vec3 rounded(float up) {
	return mix(vec3(0.47, 0.41, 0.36), vec3(1.0), smoothstep(-0.55, 0.88, up));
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
