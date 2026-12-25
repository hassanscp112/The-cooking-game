// Meat that is stacked in thin slices, seen on the cut edge of the stack, or on a strip that was shaved off it.
// kind of a slice: 0 red meat, 1 chicken, 2 tail fat. The picture flesh.png: r how high a fibre lies, g fat that runs through it, b big soft folds.
#include "res://cooking/browning.gdshaderinc"
uniform sampler2D flesh : filter_nearest_mipmap, repeat_enable;
uniform vec3 warmth = vec3(0.40, 0.215, 0.095);              // light in the shade, as on the other food

float some(float n) {
	return fract(sin(n * 127.1 + 3.7) * 43758.5453);
}

float some2(vec2 n) {
	return fract(sin(dot(n, vec2(127.1, 311.7))) * 43758.5453);
}

// soft noise along one line of its own for every slice
float along(float line, float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(some2(vec2(line, i)), some2(vec2(line, i + 1.0)), f * f * (3.0 - 2.0 * f));
}

// how it looks in the marinade, and cooked but not browned. own: 0..1, every slice has a tone of its own. g: the picture there
void meat_of(float kind, float own, vec3 g, out vec3 raw, out vec3 done) {
	float vein = smoothstep(0.80, 0.97, g.g);
	vec3 red = vec3(0.250, 0.036, 0.018) * mix(0.62, 1.25, own);
	vec3 red_done = vec3(0.215, 0.104, 0.052) * mix(0.66, 1.22, own);
	raw = mix(red, vec3(0.50, 0.235, 0.120), vein * 0.55);
	done = mix(red_done, vec3(0.42, 0.245, 0.120), vein * 0.60);
	if (kind > 1.5) {                                            // tail fat: white as wax, then clear and golden
		raw = vec3(0.640, 0.440, 0.250) * mix(0.84, 1.06, own) * mix(0.9, 1.05, g.g);
		done = vec3(0.500, 0.290, 0.105) * mix(0.80, 1.10, own);
	} else if (kind > 0.5) {                                     // chicken, yellow and red from its marinade
		raw = vec3(0.500, 0.200, 0.055) * mix(0.74, 1.15, own) * mix(0.88, 1.12, g.g);
		done = vec3(0.500, 0.285, 0.115) * mix(0.76, 1.14, own);
	}
	float speck = step(0.965, fract(g.g * 7.31 + g.b * 3.7));      // spices: pepper, sumac, a little green
	vec3 spice = own > 0.5 ? vec3(0.10, 0.012, 0.006) : vec3(0.05, 0.055, 0.012);
	raw = mix(raw, spice, speck * 0.75);
	done = mix(done, spice * 0.8, speck * 0.6);
}
