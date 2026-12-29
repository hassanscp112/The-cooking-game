// The wind of the steppe: long waves that run over the grass, the same for the ground, the tufts and what grows between them.
// Needs `drifting` out of lands/light.gdshaderinc. lands/steppe/steppe.gd sets how hard it blows.
uniform float wind_much = 0.75;
const vec2 WIND_GO = vec2(0.894, 0.447);

/// how far down a wave presses the grass at this place, 0 to 1. far: metres from the eye, the small waves end before they would be thinner than a dot
float gust(vec2 p, float far) {
	float s = dot(p, WIND_GO);
	float c = dot(p, vec2(-WIND_GO.y, WIND_GO.x));
	float bent = textureLod(drifting, p * 0.0031, 0.0).r * 0.9;
	float big = textureLod(drifting, vec2((s - TIME * 9.0) * 0.0062 + bent * 0.5, c * 0.0021 + 0.3), 0.0).r;
	float mid = textureLod(drifting, vec2((s - TIME * 7.0) * 0.0190 + bent, c * 0.0074), 0.0).r;
	float w = smoothstep(0.40, 0.74, big * 0.55 + mid * 0.45);
	if (far < 160.0) {
		float small = textureLod(drifting, vec2((s - TIME * 5.0) * 0.066 + bent * 3.0, c * 0.027 + 0.6), 0.0).r;
		w = mix(w, clamp(w * 0.72 + (small - 0.42) * 0.75, 0.0, 1.0), smoothstep(160.0, 50.0, far));
	}
	return w * wind_much;
}

/// no field of grass has one colour: straw here, still green there, over some tens and some hundreds of metres
vec3 hue(vec2 p) {
	float a = textureLod(drifting, p * 0.0017 + 0.21, 0.0).r - 0.5;
	float b = textureLod(drifting, p.yx * 0.0093 + 0.57, 0.0).r - 0.5;
	return vec3(1.0) + a * vec3(0.46, 0.14, 0.10) + b * vec3(0.34, 0.26, 0.24);
}
