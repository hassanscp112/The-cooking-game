// The torn inside of a bread, see torn.gd. UV.x: metres under its skin, UV2: where on the bite. Large and small bubbles, and a brown rim.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec3 crumb : source_color = vec3(0.95, 0.79, 0.53);
uniform vec3 crust : source_color = vec3(0.50, 0.27, 0.11);

varying vec3 at;
varying vec3 slope;

void vertex() {
	at = VERTEX;
	slope = NORMAL;
}

vec3 speck(vec3 c) {
	return fract(sin(vec3(dot(c, vec3(127.1, 311.7, 74.7)), dot(c, vec3(269.5, 183.3, 246.1)), dot(c, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
}

// x: how much in a bubble, y: how far down in it one looks, -1..1
vec2 bubbles(vec3 p, float size, float much) {
	vec3 g = p / size;
	vec3 c = floor(g - 0.5);
	vec2 best = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		vec3 k = c + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		vec3 h = speck(k);
		vec3 d = (g - k - 0.22 - 0.56 * h) * vec3(0.80, 1.18, 1.0);
		float r = 0.46 * (0.35 + 0.65 * fract(h.x * 7.7 + h.y * 3.1)) * step(fract(h.z * 9.1), much);
		float in_ = r > 0.0 ? 1.0 - smoothstep(r * 0.80, r, length(d)) : 0.0;
		if (in_ > best.x) {
			best = vec2(in_, d.y / r);
		}
	}
	return best;
}

void fragment() {
	vec3 p = floor(at * 900.0) / 900.0;
	float grain = speck(floor(at * 700.0)).x;
	vec3 c = crumb * (0.84 + 0.20 * grain);
	vec2 fine = bubbles(p, 0.0042, 0.75);
	vec2 big = bubbles(p + 0.37, 0.0125, 0.65 * smoothstep(0.003, 0.008, UV.x));
	float hole = max(fine.x * 0.55, big.x);
	float low = big.x > 0.3 ? big.y : fine.y;
	c *= mix(vec3(1.0), mix(vec3(0.80, 0.72, 0.62), vec3(0.46, 0.35, 0.24), smoothstep(-0.7, 0.8, low)), hole);
	c = mix(crust * (0.85 + 0.3 * grain), c, smoothstep(0.0012, 0.0034, UV.x + 0.0008 * grain));
	ALBEDO = c * (0.90 + 0.22 * slope.y);              // the dents are painted: with their true slopes the ink draws lines into them
	vec3 flat_ = normalize(NORMAL);
	NORMAL = normalize(mix(flat_, VIEW, 0.55));
}
