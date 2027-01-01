// What all liquid shares: light goes into it and comes out again, and one lantern is mirrored in it wherever you stand.
vec4 mirror(vec3 n, vec3 v, float dull) {              // rgb-free: x lantern, y glow around it, z skim
	vec3 away = normalize(vec3(-v.x, 0.0, -v.z) + vec3(1e-4));
	vec3 side = vec3(-away.z, 0.0, away.x);
	vec3 m = reflect(-v, n);
	float a1 = dot(m, normalize(away * 0.80 + vec3(0.0, 0.80, 0.0) - side * 0.30));
	float a2 = dot(m, normalize(away * 0.95 + vec3(0.0, 0.50, 0.0) + side * 0.55));
	float skim = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	return vec4(smoothstep(0.972, 0.984, a1) + smoothstep(0.988, 0.993, a2) * 0.6, smoothstep(0.80, 1.0, a1), skim, 0.0) * dull;
}

// Boiled food is never as pure a colour as paint, and where a strong one is bright too it seems to glow: a tomato soup was blood, pumpkin a
// lamp, spinach a potion. Not named "cooked": that is what every food calls how done it is, and food includes this file too. col: linear, clear: 1 for water, tea and oil, which keep theirs
vec3 calm_colour(vec3 col, float clear) {
	float most = max(col.r, max(col.g, col.b));
	float strong = (most - min(col.r, min(col.g, col.b))) / max(most, 0.001);
	vec3 c = mix(col, vec3(dot(col, vec3(0.45, 0.45, 0.10))), 0.10 * strong);
	c *= min(1.0, mix(1.0, 0.70, smoothstep(0.35, 0.95, strong)) / max(most, 0.001));
	return mix(c, col, clear);
}
