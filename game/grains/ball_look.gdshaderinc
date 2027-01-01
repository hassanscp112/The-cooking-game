// What one chickpea looks like: round, a small beak, a faint furrow behind it, and its own thin dark edge
uniform float beak = 1.0;                // 0: a pea, a lentil or a grain of rice, they have neither beak nor furrow
varying vec3 ball;
varying flat vec3 own;
varying vec3 n_;
varying vec3 at;

vec3 peel(vec3 v) {
	vec3 n = normalize(n_);
	vec3 b = normalize(ball);
	float furrow = (1.0 - smoothstep(0.04, 0.16, abs(b.z))) * smoothstep(-0.35, 0.35, b.x) * smoothstep(-0.2, 0.3, b.y);
	vec3 c = own * (1.0 - 0.15 * furrow * beak);
	c *= mix(vec3(1.0), vec3(0.90, 0.78, 0.58), smoothstep(0.90, 0.98, b.x) * beak);
	float face = clamp(dot(n, v), 0.0, 1.0);
	return c * (0.34 + 0.66 * smoothstep(0.12, 0.62, face));
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.65 + 0.35, 0.0, 1.0) / PI;
}
