// Minced meat, coloured by what is in it. grains.png: r how high the strand lies here, g which strand it is, b the number of a speck (0: none).
uniform sampler2D grains : filter_nearest, repeat_enable;
uniform float fatty = 0.25;
uniform float onion = 0.15;
uniform float herbs = 0.12;
uniform float beef = 0.0;
uniform float mixed = 1.0;
uniform float worked = 1.0;              // kneaded meat is smoother, its strands stick together

// at: in repeats of the picture. raw: what it looks like now. done: cooked, not browned. high: how high this dot lies
void mince(vec2 at, float patch_, out vec3 raw, out vec3 done, out float high) {
	vec3 g = textureLod(grains, at, 0.0).rgb;
	high = g.r;
	float lump = patch_ * (1.0 - mixed);                                  // not mixed yet: fat here, lean there
	float is_fat = step(g.g, clamp(fatty * 0.95 + lump * 0.9, 0.0, 1.0));
	float deep = mix(0.42, 0.66, worked) + mix(0.62, 0.40, worked) * g.r;
	vec3 lean = mix(vec3(0.290, 0.058, 0.038), vec3(0.215, 0.032, 0.026), beef) * mix(0.84, 1.16, fract(g.g * 7.3));
	raw = mix(lean, vec3(0.52, 0.33, 0.23), is_fat * mix(0.9, 0.42, worked)) * deep;
	done = mix(vec3(0.150, 0.072, 0.040), vec3(0.340, 0.205, 0.110), is_fat * 0.7) * deep * mix(0.85, 1.15, fract(g.g * 7.3));
	float is_onion = step(0.01, g.b) * step(g.b, onion);
	raw = mix(raw, vec3(0.56, 0.42, 0.33) * (0.6 + 0.4 * g.r), is_onion * 0.6);
	done = mix(done, vec3(0.42, 0.25, 0.10), is_onion * 0.7);
	float is_herb = step(1.0 - herbs, g.b);
	raw = mix(raw, vec3(0.070, 0.165, 0.026), is_herb * 0.95);
	done = mix(done, vec3(0.040, 0.050, 0.014), is_herb * 0.8);
}
