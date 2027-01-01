// Small round things that lie on a soup, hundreds of them without a mesh: bubbles that come and go, and little eyes of fat.
// Every cell of a fine net has room for one. How many there are is said for each place, they grow out of nothing where there are more.
const vec2 FIVE[5] = { vec2(1.0, 0.0), vec2(0.309, 0.951), vec2(-0.809, 0.588), vec2(-0.809, -0.588), vec2(0.309, -0.951) };

vec4 four(vec2 i) {
	return fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i, vec2(269.5, 183.3)), dot(i, vec2(419.2, 371.9)), dot(i, vec2(71.3, 157.9)))) * 43758.55);
}

// x: 0 outside .. 1 inside, y: 1 on its rim, zw: from its middle, its edge is 1
vec4 pearl(vec2 q, float many, float pace, float biggest) {
	vec2 i = floor(q);
	vec4 h = four(i);
	float age = pace > 0.0 ? fract(TIME * pace * (0.6 + 0.8 * h.w) + h.x * 7.0) : 0.6;
	float r = mix(0.42, 1.0, h.w * h.w) * biggest * smoothstep(0.0, 0.14, many - h.z * 0.98) * smoothstep(0.0, 0.30, age) * (1.0 + 0.10 * age);
	vec2 d = (q - i - mix(vec2(biggest), vec2(1.0 - biggest), h.xy)) / max(r, 0.001);
	float l = length(d);
	float in_ = (1.0 - smoothstep(0.86, 1.06, l)) * step(0.02, r);
	return vec4(in_, in_ * smoothstep(0.45, 0.88, l), d);
}
