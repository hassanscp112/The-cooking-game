// The gusts that run over the reeds and the water. lands/marsh/marsh.gd says how strong and from where.
uniform vec2 wind_way = vec2(0.88, 0.47);
uniform float wind_much = 0.6;

/// how hard it blows here just now, 0 to 1: bands across the wind that travel with it
float gust(vec2 p) {
	float s = dot(p, wind_way);
	float c = dot(p, vec2(-wind_way.y, wind_way.x));
	float n = textureLod(drifting, vec2(s * 0.0062 - TIME * 0.028, c * 0.0024), 0.0).r * 0.65 + textureLod(drifting, vec2(s * 0.021 - TIME * 0.075, c * 0.009 + 0.3), 0.0).r * 0.35;
	return smoothstep(0.36, 0.64, n) * wind_much;
}
