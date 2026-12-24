// The evening on everything that never moves: soft light from the sky between the trees, and the camp fire, which is worked out here and
// not by a lamp, so that it can throw the shadows painted into the corners and costs next to nothing.
uniform vec3 fire_at = vec3(0.0, 0.5, 0.0);
uniform vec3 fire_light = vec3(0.0);
uniform float evening = 1.0;                                 // how much light the sky still gives, see Night.EVENING

const vec3 WARM = vec3(1.0, 1.14, 1.42);                     // further off the light is less red than the flames themselves

/// what a face gets from above (cool) and from the lit ground (warm)
vec3 from_sky(vec3 face) {
	return mix(vec3(0.085, 0.066, 0.052), vec3(0.150, 0.200, 0.192), face.y * 0.5 + 0.5) * evening;
}

/// what a spot gets from the fire; `soft` 1: it takes light from all sides, like leaves
vec3 from_fire(vec3 at, vec3 face, float seen, float soft) {
	vec3 to = fire_at - at;
	float d2 = dot(to, to);
	float nl = clamp(dot(face, to) / sqrt(d2 + 0.01) * 0.72 + 0.28, 0.0, 1.0);      // a fire is a big soft light, not a point
	float reach = clamp(1.0 - d2 / 260.0, 0.0, 1.0);
	return fire_light * WARM * (mix(nl, 0.55, soft) * seen * reach * reach / (1.15 + d2 * 0.048));
}
