// The shape of an open egg, the same for its white, for the part of it that is still like glass, and for the yolk's edge.
// It is a round cloth: UV.x from the middle to the edge, UV.y which of the 32 rays, UV2.x 1 for its top and 0 for its underside.
uniform vec4 ray[32];                    // how far it reaches there, how set its edge is, how far it hangs down, how brown it is
uniform float high = 0.004;              // of the white in the middle, metres
uniform float mid = 0.0;                 // how set the middle is
uniform vec2 yolk_at = vec2(0.0);
uniform vec4 yolk = vec4(0.019, 0.016, 0.0, 0.0);      // how wide, how high, how firm, how much it has run out
uniform float over = 0.0;                // 1: it lies on its yolk
uniform float beaten = 0.0;              // 1: white and yolk are one
uniform float curl = 0.0;                // a fried edge stands up a little

float egg_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9, 78.2)), dot(i + vec2(1, 0), vec2(12.9, 78.2)), dot(i + vec2(0, 1), vec2(12.9, 78.2)), dot(i + vec2(1, 1), vec2(12.9, 78.2)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

vec4 egg_ray(float a) {
	float k = a * 32.0;
	int i = int(floor(k)) % 32;
	return mix(ray[i], ray[(i + 1) % 32], fract(k));
}

/// the thick part of the white, close around the yolk
float egg_thick(vec2 p) {
	float d = max(0.0, length(p - yolk_at) - yolk.x * 0.8) / 0.016;
	return exp(-d * d) * (1.0 - beaten) * (1.0 - yolk.w * 0.7);
}

/// how set it is there
float egg_set(float q, vec4 r, vec2 p) {
	float s = mix(mid, r.y, smoothstep(0.30, 1.0, q));
	return s - egg_thick(p) * 0.22 * (1.0 - mid) + (egg_noise(p * 260.0) - 0.5) * 0.14;
}

/// stirred: yellow streaks that become more, until all of it is
float egg_mixed(vec2 p) {
	float n = egg_noise(p * 75.0 + egg_noise(p * 40.0) * 3.0);
	return smoothstep(n - 0.12, n + 0.12, beaten * 1.24 - 0.12);
}

vec3 egg_top(float q, float a) {
	vec4 r = egg_ray(a);
	vec2 p = vec2(cos(a * TAU), sin(a * TAU)) * q * r.x;
	float round = sqrt(max(0.0, 1.0 - q * q * q * q));
	float h = high * (0.30 + 0.70 * round) * step(q, 0.999) + 0.0032 * egg_thick(p) * round * (1.0 - 0.6 * over);
	h += (egg_noise(p * 95.0 + 3.0) - 0.4) * 0.0016 * smoothstep(0.4, 1.0, r.y) * smoothstep(0.25, 0.7, q);      // it sets in waves
	h += curl * r.w * 0.0035 * smoothstep(0.86, 1.0, q);
	h -= r.z * smoothstep(0.40, 1.0, q) * (0.6 + 0.4 * q);
	return vec3(p.x, h, p.y);
}

vec3 egg_under(float q, float a) {
	vec4 r = egg_ray(a);
	vec2 p = vec2(cos(a * TAU), sin(a * TAU)) * q * r.x;
	float h = curl * r.w * 0.0030 * smoothstep(0.86, 1.0, q);
	h -= r.z * smoothstep(0.40, 1.0, q) * (0.6 + 0.4 * q);
	float d = length(p - yolk_at) / (yolk.x * 1.35);
	h -= over * (1.0 - beaten) * yolk.y * 0.42 * smoothstep(1.0, 0.0, d);                    // lying on its yolk, that shows as a hill from above
	h -= over * (egg_noise(p * 95.0 + 7.0) - 0.4) * 0.0016 * smoothstep(0.1, 0.7, q);
	return vec3(p.x, h, p.y);
}
