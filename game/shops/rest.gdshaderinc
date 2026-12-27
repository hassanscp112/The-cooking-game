// The eye gets used to a dim room: corners come up, and beside a lamp it is bright but never white
float rest(vec3 light) {
	float m = max(light.r, max(light.g, light.b)) + 0.02;
	return 2.6 * pow(m, -0.25) / (1.0 + 0.62 * m);
}

// too bright for a picture: all three go down together, so it stays the colour of the lamp and does not turn yellow
vec3 keep(vec3 c) {
	return c / max(1.0, max(c.r, max(c.g, c.b)) * 1.02);
}

// what comes in through door and hatch: never as blue as the sky itself, and at night next to nothing beside the lamps
vec3 day_in(vec3 up, vec3 down, vec3 sun) {
	vec3 d = up * 1.7 + down * 0.45 + sun * 0.65;
	float g = dot(d, vec3(0.3, 0.59, 0.11));
	return mix(d, vec3(g) * vec3(1.03, 1.0, 0.92), 0.45) * smoothstep(0.0, 0.9, g + 0.12);
}
