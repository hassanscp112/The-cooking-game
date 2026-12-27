// The light of a fire close by on food: pizza and bread in the oven, bread on a stick over the camp fire.
uniform float burns = 0.0;                                           // how strong it is, 0 away from it
uniform vec3 blaze = vec3(0.0);                                      // where it burns, in the world

vec3 oven_light(vec3 at, vec3 face, float t) {
	vec3 to = blaze - at;
	float d2 = dot(to, to);
	float nl = clamp(dot(face, normalize(to + vec3(0.0, 0.06, 0.0))) * 0.75 + 0.25, 0.0, 1.0);
	float flick = 0.90 + 0.07 * sin(t * 7.0) + 0.05 * sin(t * 17.0);
	return vec3(1.0, 0.60, 0.30) * burns * flick * (nl * 0.17 / (0.045 + d2) + 0.32);
}

// the fire mirrored in what is wet
float oven_glint(vec3 at, vec3 face, vec3 eye) {
	return pow(clamp(dot(face, normalize(normalize(blaze + vec3(0.0, 0.05, 0.0) - at) + normalize(eye - at))), 0.0, 1.0), 36.0) * burns;
}

// the hot clay all round lights what the fire doesn't see. A pizza lies low and needs little of it
vec3 hot_clay(vec3 face) {
	return vec3(1.0, 0.66, 0.33) * burns * (1.45 + 0.55 * face.y);
}

// a loaf stands up high: one sees mostly its shady side
vec3 oven_glow(vec3 at, vec3 face, float t) {
	return oven_light(at, face, t) + hot_clay(face);
}

// what lies in the oven is lit by the fire and not by the evening outside
vec3 by_the_fire(vec3 c) {
	return c * mix(1.0, 0.25, min(1.0, burns * 1.2));
}
