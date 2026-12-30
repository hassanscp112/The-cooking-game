// Lanterns and hearths of the marsh, the eight nearest ones (lands/marsh/marsh.gd picks them, and they only burn when it gets dark).
uniform vec4 lamps[8];                                        // where (x, y, z), how strong
uniform vec3 lamp_light = vec3(0.0);

vec3 from_lamps(vec3 at, vec3 face) {
	if (lamp_light.r < 0.01) {
		return vec3(0.0);
	}
	float much = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 to = lamps[i].xyz - at;
		float d2 = dot(to, to);
		much += lamps[i].w * clamp(dot(face, to) / sqrt(d2 + 0.01) * 0.7 + 0.3, 0.0, 1.0) / (0.85 + d2 * 0.42) * pow(clamp(1.0 - d2 / 150.0, 0.0, 1.0), 2.0);
	}
	return lamp_light * much * 1.2 / (1.0 + much * 0.75);          // beside the lamp it is bright, not glaring
}
