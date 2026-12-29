// Which flowers cover a spot: one small picture for the whole land, a channel for each colour (0 to 1). By day red, yellow, white and blue; in the evening they shut,
// and where the yellow ones stand the pale ones of the night open.
uniform sampler2D bloom : filter_linear, repeat_disable;
uniform vec3 petal[5];                                       // red, yellow, white, blue, and the pale night flower
uniform float awake = 1.0;                                    // 1 all are open, 0 all are shut
uniform float night = 0.0;                                    // how far the night flowers are open

float speck(vec2 p) {                                          // rnd() of light.gdshaderinc makes rows: good for soft fades, bad for flowers
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

/// flowers stand in clumps, a few steps wide, with grass between them: about 1 in the middle
float clump(vec2 p) {
	float a = textureLod(drifting, p * 0.021 + 0.13, 0.0).r * 0.55 + textureLod(drifting, p * 0.077 + 0.71, 0.0).r * 0.45;
	return 0.30 + 1.25 * smoothstep(0.40, 0.60, a);
}

/// the colour of a meadow with its flowers, seen from `far` metres; along: how flat one looks over it (0 to 1). From the side the flowers hide the grass, from above one sees between them
vec3 with_flowers(vec3 grass, vec4 m, vec2 p, float far, float along) {
	m = clamp(m, 0.0, 1.0);
	float all = m.r + m.g + m.b + m.a;
	if (all < 0.01) {
		return grass;
	}
	float shut = mix(0.42, 1.0, awake);
	vec3 one[4];
	one[0] = petal[0] * mix(0.50, 1.0, awake);
	one[1] = mix(petal[1] * mix(0.50, 1.0, awake), petal[4], night);
	one[2] = petal[2] * mix(0.55, 1.0, awake);
	one[3] = petal[3] * mix(0.70, 1.0, awake);
	vec4 w = m * vec4(shut, mix(shut, 1.0, night), shut, shut);
	float most = max(max(w.x, w.y), max(w.z, w.w));
	float s = log2(210.0 / far * mix(1.0, 0.7, along));
	float f = floor(s);
	vec3 col = grass;
	float thick = clamp((w.x + w.y + w.z + w.w) * mix(0.58, 0.32, along), 0.0, 0.74) * mix(clump(p), 1.0, 0.75 * smoothstep(120.0, 700.0, far));
	vec3 mean = (one[0] * w.x + one[1] * w.y + one[2] * w.z + one[3] * w.w) / max(w.x + w.y + w.z + w.w, 0.001);
	col = mix(col, mean * 0.92, thick * smoothstep(8.0, 60.0, far) * 0.62);
	for (int i = 0; i < 2; i++) {                              // single dots of colour, as big as the picture's own; two sizes that melt into each other as one comes closer
		float on = i == 0 ? 1.0 - smoothstep(0.55, 1.0, s - f) : smoothstep(0.55, 1.0, s - f);
		if (on < 0.02) {
			continue;
		}
		vec2 cell = floor(p * exp2(f + float(i)));
		float r = speck(cell);
		if (r < thick) {
			float k = r / thick * (w.x + w.y + w.z + w.w);
			vec3 c = k < w.x ? one[0] : (k < w.x + w.y ? one[1] : (k < w.x + w.y + w.z ? one[2] : one[3]));
			c *= 0.70 + 0.55 * speck(cell + 9.0);
			col = mix(col, c, on * smoothstep(1.5, 11.0, far) * 0.90);
		}
	}
	return col;
}
