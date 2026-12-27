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
	float deep = mix(0.50, 1.10, smoothstep(0.25, 0.95, high)) * mix(0.88, 1.12, g.g);       // dark between the strands, light on their backs
	vec3 lean = mix(vec3(0.315, 0.126, 0.084), vec3(0.285, 0.102, 0.066), mix_.a);           // brown red. Any redder, and the lamp makes jam of it
	lean *= mix(0.80, 1.08, smoothstep(0.10, 0.45, g.g));                                   // no two strands come from the same piece
	lean = mix(lean, vec3(0.380, 0.200, 0.132), fat * (0.20 + 0.50 * worked));               // fat is rubbed into it
	float pale = smoothstep(1.02 - fat * 1.5, 1.06 - fat * 1.5, g.g);                        // and whole strands of it are half fat
	lean = mix(lean, vec3(0.520, 0.320, 0.220), pale * mix(0.62, 0.42, worked));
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
	raw = mix(raw, vec3(0.60, 0.450, 0.320) * mix(0.70, 1.05, high), white * 0.72);
	done = mix(done, vec3(0.45, 0.290, 0.165) * lit, white * 0.75);
	raw = mix(raw, vec3(0.56, 0.44, 0.32) * lit, chip * 0.60);
	done = mix(done, vec3(0.42, 0.25, 0.10) * lit, chip * 0.7);
	raw = mix(raw, vec3(0.115, 0.265, 0.040) * lit, leaf);
	done = mix(done, vec3(0.040, 0.050, 0.014) * lit, leaf * 0.8);
}

void mince(vec2 at, float patch_, out vec3 raw, out vec3 done, out float high) {
	mince_of(vec4(fatty, onion, herbs, beef), at, patch_, raw, done, high);
}
