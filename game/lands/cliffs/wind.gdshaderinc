// The wind from the sea, the same for all that bends in it. Needs `drifting` out of lands/light.gdshaderinc. lands/cliffs/cliffs.gd says how hard it blows and how far it has gone.
uniform vec4 gale = vec4(0.97, -0.24, 0.45, 0.0);            // which way (x, z), how hard (0 to 1), how far in metres

/// how hard a gust presses here, 0 to 1. far: metres from the eye
float gust(vec2 p, float far) {
	float s = dot(p, gale.xy) - gale.w;
	float c = dot(p, vec2(-gale.y, gale.x));
	float bent = textureLod(drifting, p * 0.0031, 0.0).r * 0.9;
	float big = textureLod(drifting, vec2(s * 0.0062 + bent * 0.5, c * 0.0021 + 0.3), 0.0).r;
	float mid = textureLod(drifting, vec2(s * 0.0190 + bent, c * 0.0074), 0.0).r;
	float w = smoothstep(0.38, 0.72, big * 0.55 + mid * 0.45);
	if (far < 120.0) {
		float small = textureLod(drifting, vec2(s * 0.066 + bent * 3.0, c * 0.027 + 0.6), 0.0).r;
		w = mix(w, clamp(w * 0.72 + (small - 0.42) * 0.75, 0.0, 1.0), smoothstep(120.0, 40.0, far));
	}
	return clamp(w * (0.35 + gale.z) + gale.z * 0.55 - 0.15, 0.0, 1.0);
}
