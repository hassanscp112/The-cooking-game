// Meat that is stacked in thin slices, seen on the cut edge of the stack, or on a strip that was shaved off it.
// kind of a slice: 0 red meat, 1 chicken, 2 tail fat. The picture flesh.png: r how high a fibre lies, g fat that runs through it, b big soft folds.
#include "res://cooking/browning.gdshaderinc"
uniform sampler2D flesh : filter_nearest_mipmap, repeat_enable;
uniform vec3 warmth = vec3(0.40, 0.215, 0.095);              // light in the shade, as on the other food

uniform vec3 fresh = vec3(1.0);                              // raw on the table: so dark are red meat, chicken and fat there, like the piece they were cut off (cutting/sheets.gd)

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
	vec3 red = vec3(0.440, 0.115, 0.062) * mix(0.62, 1.25, own);
	vec3 red_done = vec3(0.500, 0.335, 0.225) * mix(0.66, 1.22, own);
	raw = mix(red, vec3(0.50, 0.235, 0.120), vein * 0.55);
	done = mix(red_done, vec3(0.68, 0.52, 0.34), vein * 0.60);
	if (kind > 1.5) {                                            // tail fat: white as wax, then clear and golden
		raw = vec3(0.640, 0.440, 0.250) * mix(0.84, 1.06, own) * mix(0.9, 1.05, g.g);
		done = vec3(0.720, 0.560, 0.330) * mix(0.80, 1.10, own);
	} else if (kind > 0.5) {                                     // chicken, yellow and red from its marinade
		raw = vec3(0.640, 0.335, 0.085) * mix(0.80, 1.12, own) * mix(0.88, 1.12, g.g);
		done = vec3(0.740, 0.590, 0.390) * mix(0.76, 1.14, own);
	}
	float speck = step(0.965, fract(g.g * 7.31 + g.b * 3.7));      // spices: pepper, sumac, a little green
	vec3 spice = own > 0.5 ? vec3(0.10, 0.012, 0.006) : vec3(0.05, 0.055, 0.012);
	raw = mix(raw * (kind > 1.5 ? fresh.z : kind > 0.5 ? fresh.y : fresh.x), spice, speck * 0.75);
	done = mix(done, spice * 0.8, speck * 0.6);
}

// Its outside, basted by its own fat: golden, then a glowing chestnut, and black only when it is forgotten. The steps of brown are those of all food
vec3 crust(float kind, vec3 done, float brown, vec3 g) {
	brown = max(brown, 0.0);
	vec3 c = browned(done, brown * 0.84, mix(0.5, g.r, 0.75));
	vec3 fat = kind > 0.5 ? vec3(0.62, 0.37, 0.125) : vec3(0.375, 0.215, 0.100);
	float good = smoothstep(0.12, 0.42, brown) * (1.0 - smoothstep(0.74, 0.98, brown));
	return mix(c, fat * mix(0.62, 1.18, g.r), good * 0.70);
}
