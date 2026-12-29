// Photo tiles on land of any size. Further away a tile covers twice as much ground, and twice as much again, so that its dots stay about as big as the
// picture's and nothing repeats before one's eyes. How big it is only depends on how far away it is.
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_enable;
uniform float grows = 9.0;                                   // metres from the eye where a tile begins to grow
const vec3 GREY = vec3(0.3, 0.59, 0.11);

/// which tile, where on the ground, how far away, and how flat one looks along it (0 to 1)
vec3 stuff(float which, vec2 p, float far, float along) {
	float s = max(log2(far / grows), 0.0);
	float f = floor(s);
	float big = 0.5 * exp2(-f);
	float lod = max(log2(max(far, 0.4) * 0.50 * big) + 0.35 - 0.6 * log2(max(along, 0.12)), 0.0);
	vec3 c = textureLod(tiles, vec3(p * big, which), lod).rgb;
	float t = smoothstep(0.35, 1.0, s - f);
	if (t > 0.0) {
		c = mix(c, textureLod(tiles, vec3(p * big * 0.5 + 0.37, which), max(lod - 1.0, 0.0)).rgb, t);
	}
	return c;
}

/// the side of a rock: seen from the direction it faces most
vec2 side_of(vec3 at, vec3 face) {
	vec3 a = abs(face);
	return a.y > max(a.x, a.z) * 1.15 ? at.xz : vec2(a.x > a.z ? at.z : at.x, -at.y);
}
