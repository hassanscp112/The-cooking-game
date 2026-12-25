// Minced meat, coloured by what is in it. grains.png: r how high the strand lies here, g which strand it is, b the number of a white bit (0: none),
// a the number of a green bit (1: none). The more there is of something, the more of its numbers show.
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
	vec4 g = textureLod(grains, at, 0.0);
	high = g.r;
	float fat = clamp(mix_.r + patch_ * (1.0 - mixed) * 0.5, 0.0, 1.0);      // not mixed yet: fat here, lean there
	float all_fat = smoothstep(0.50, 0.80, fat);                            // a heap of nothing but fat, onions or herbs has their colour
	float all_pale = smoothstep(0.35, 0.70, mix_.g);
	float all_green = smoothstep(0.25, 0.60, mix_.b);
	float deep = mix(0.52, 1.06, smoothstep(0.10, 0.85, high)) * mix(0.90, 1.10, g.g);
	vec3 lean = mix(vec3(0.345, 0.082, 0.060), vec3(0.265, 0.046, 0.036), mix_.a);
	lean = mix(lean, vec3(0.430, 0.175, 0.130), fat * (0.30 + 0.80 * worked));      // fat is rubbed into it
	raw = mix(lean, vec3(0.74, 0.60, 0.46), all_fat);
	raw = mix(raw, vec3(0.74, 0.70, 0.56), all_pale);
	raw = mix(raw, vec3(0.070, 0.150, 0.026), all_green) * deep;
	done = mix(vec3(0.220, 0.128, 0.072), vec3(0.45, 0.290, 0.165), all_fat);
	done = mix(done, vec3(0.50, 0.33, 0.14), all_pale);
	done = mix(done, vec3(0.050, 0.060, 0.016), all_green) * deep;
	float white = step(0.001, g.b) * step(g.b, min(fat * 1.5, 0.62) * (1.0 - 0.35 * worked)) * (1.0 - all_fat) * (1.0 - all_pale);
	float chip = step(1.0 - min(mix_.g * 1.3, 0.36), g.b) * (1.0 - all_pale);
	float leaf = step(g.a, min(mix_.b * 8.0, 0.85)) * (1.0 - all_green);
	float lit = 0.80 + 0.25 * high;
	raw = mix(raw, vec3(0.80, 0.665, 0.52) * lit, white * 0.92);
	done = mix(done, vec3(0.45, 0.290, 0.165) * lit, white * 0.75);
	raw = mix(raw, vec3(0.62, 0.52, 0.40) * lit, chip * 0.75);
	done = mix(done, vec3(0.42, 0.25, 0.10) * lit, chip * 0.7);
	raw = mix(raw, vec3(0.115, 0.265, 0.040) * lit, leaf);
	done = mix(done, vec3(0.040, 0.050, 0.014) * lit, leaf * 0.8);
}

void mince(vec2 at, float patch_, out vec3 raw, out vec3 done, out float high) {
	mince_of(vec4(fatty, onion, herbs, beef), at, patch_, raw, done, high);
}
