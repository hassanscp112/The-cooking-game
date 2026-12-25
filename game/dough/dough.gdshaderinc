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
