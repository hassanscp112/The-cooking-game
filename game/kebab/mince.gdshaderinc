// Minced meat, coloured by what is in it. grains.png: r how high the strand lies here, g which strand it is, b the number of a speck (0: none).
uniform sampler2D grains : filter_nearest, repeat_enable;
uniform float fatty = 0.25;             // shares of the weight
uniform float onion = 0.10;
uniform float herbs = 0.02;
uniform float beef = 0.0;
uniform float mixed = 1.0;
uniform float worked = 1.0;              // kneaded meat is smoother, its strands stick together

// at: in repeats of the picture. raw: what it looks like now. done: cooked, not browned. high: how high this dot lies
// mix_: r tail fat, g onion, b herbs, a beef
void mince_of(vec4 mix_, vec2 at, float patch_, out vec3 raw, out vec3 done, out float high) {
	vec3 g = textureLod(grains, at, 0.0).rgb;
	high = g.r;
	float lump = patch_ * (1.0 - mixed);                                  // not mixed yet: fat here, lean there
	float is_fat = step(g.g, clamp(mix_.r * 1.75 + lump * 0.9, 0.0, 1.0));       // tail fat is lighter than meat: it fills more than its weight
	float pale = step(1.0 - smoothstep(0.22, 0.85, mix_.g), g.g) * (1.0 - is_fat);      // a lot of onion is no longer specks between the meat
	float green = step(1.0 - smoothstep(0.12, 0.75, mix_.b), fract(g.g * 5.1));
	float own = fract(g.g * 7.3);                                          // every crumb has a tone of its own
	float deep = mix(0.26, 0.36, worked) + mix(0.92, 0.82, worked) * g.r;
	vec3 lean = mix(vec3(0.470, 0.120, 0.088), vec3(0.340, 0.055, 0.042), mix_.a) * mix(0.60, 1.30, own);
	raw = mix(lean, vec3(0.82, 0.56, 0.44) * mix(0.78, 1.06, fract(own * 3.7)), is_fat * mix(0.95, 0.80, worked)) * deep;
	done = mix(vec3(0.225, 0.118, 0.066) * mix(0.66, 1.20, own), vec3(0.45, 0.290, 0.165), is_fat * 0.75) * deep;
	raw = mix(raw, vec3(0.86, 0.83, 0.72) * mix(0.74, 1.10, fract(own * 5.3)) * mix(deep, 1.0, 0.35), pale);
	done = mix(done, vec3(0.50, 0.33, 0.14) * mix(0.7, 1.1, own) * deep, pale);
	raw = mix(raw, vec3(0.085, 0.185, 0.030) * mix(0.55, 1.35, own) * deep * 1.4, green);
	done = mix(done, vec3(0.050, 0.060, 0.016) * deep * 1.4, green);
	float is_onion = step(0.01, g.b) * step(g.b, min(mix_.g * 1.5, 0.7)) * (1.0 - pale);
	raw = mix(raw, vec3(0.56, 0.42, 0.33) * (0.6 + 0.4 * g.r), is_onion * 0.6);
	done = mix(done, vec3(0.42, 0.25, 0.10), is_onion * 0.7);
	float is_herb = step(1.0 - min(mix_.b * 5.0, 0.6), g.b);
	raw = mix(raw, vec3(0.070, 0.165, 0.026), is_herb * 0.95);
	done = mix(done, vec3(0.040, 0.050, 0.014), is_herb * 0.8);
}

void mince(vec2 at, float patch_, out vec3 raw, out vec3 done, out float high) {
	mince_of(vec4(fatty, onion, herbs, beef), at, patch_, raw, done, high);
}
