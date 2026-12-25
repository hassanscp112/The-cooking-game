// Where a noodle runs: along the soft strings that strands.gd moves (a small picture: one row for each string). For strand.gdshader and its shadow.
uniform sampler2D guides : filter_nearest, repeat_disable;      // xyz: place, w: how deep under the soup (below 0: over it)
uniform int points = 17;
uniform int live = 12;                 // so many strings are in use
uniform float drawn = 72.0;            // so many strands
uniform float own = 0.0;               // 1: few and thick, each has a string for itself
uniform float loose = 0.0;             // 1: they lie about, 0: they hang side by side
uniform float thick = 0.003;           // metres across
uniform float spread = 0.012;          // how far the strands stand from their strings
uniform vec3 pinch = vec3(0.0);        // held together at its start, its middle, its end: 0..1
uniform float bulge = 0.0;             // 1: still a lump, 0: the same thickness all along
uniform float tip = 0.0;               // this share of it is a round end
uniform float uneven = 0.0;            // made by hand

uniform float least = -999.0;          // the table under them
uniform int walls = 0;                 // or the wall of the pot or bowl they lie in, from its floor to its rim: how far out, how high
uniform vec2 wall[8];
uniform int lids = 0;                  // things that lie on them, and press them down
uniform mat4 lid[8];                   // in the space of each: -1..1 is what it covers

vec4 knot(int g, int i) {
	return texelFetch(guides, ivec2(clamp(i, 0, points - 1), g), 0);
}

// a smooth line through all points of a string; d: which way it goes there
vec4 along(int g, float t, out vec3 d) {
	float f = clamp(t, 0.0, 1.0) * float(points - 1);
	int i = min(int(f), points - 2);
	float u = f - float(i);
	vec4 b = knot(g, i);
	vec4 c = knot(g, i + 1);
	vec4 a = i > 0 ? knot(g, i - 1) : 2.0 * b - c;
	vec4 e = i < points - 2 ? knot(g, i + 2) : 2.0 * c - b;
	vec4 k1 = (c - a) * 0.5;
	vec4 k2 = a - 2.5 * b + 2.0 * c - 0.5 * e;
	vec4 k3 = (e - a) * 0.5 + (b - c) * 1.5;
	d = (k1 + (2.0 * k2 + 3.0 * k3 * u) * u).xyz;
	return b + (k1 + (k2 + k3 * u) * u) * u;
}

// a rope with round ends needs its cuts there
float place_of(float t) {
	return tip > 0.0 ? 0.5 - 0.5 * cos(PI * t) : t;
}

// how thick it is there, 1: as thick as it is on the whole
float body(float t, float seed) {
	float m = abs(t - 0.5) * 2.0;
	float lump = 1.2247 * sqrt(max(1.0 - m * m, 0.0));
	float c = clamp((m - 1.0 + tip) / max(tip, 0.0001), 0.0, 1.0);
	float k = mix(tip > 0.0 ? sqrt(max(1.0 - c * c, 0.0)) : 1.0, lump, bulge);
	return k * (1.0 + uneven * (0.6 * sin(t * 15.0 + seed * 40.0) + 0.4 * sin(t * 33.0 + seed * 90.0) - 0.7 * (1.0 - m * m)));
}

// the place of strand n at t, and which way it goes. w -9: something lies on it there, it isn't drawn
vec4 strand(float n, vec3 o, float seed, float t, out vec3 d) {
	int g1;
	int g2;
	float m;
	if (own > 0.5) {
		g1 = int(n + 0.5) % live;
		g2 = g1;
		m = 0.0;
	} else if (loose > 0.5) {
		g1 = int(n + 0.5) % live;
		g2 = live < 3 ? g1 : (g1 + 2) % live;
		m = fract(seed * 7.13) * 0.30;
	} else {
		float f = seed * float(live - 1);
		g1 = int(f);
		g2 = min(g1 + 1, live - 1);
		m = fract(f);
	}
	vec3 d1;
	vec3 d2;
	vec4 a = along(g1, t, d1);
	vec4 b = along(g2, t, d2);
	d = mix(d1, d2, m);
	vec4 q = mix(a, b, m);
	vec3 w = vec3(sin(t * 11.0 + seed * 40.0), sin(t * 8.0 + seed * 77.0), sin(t * 9.5 + seed * 121.0));
	float tight = clamp(pinch.x * exp(-t * t * 90.0) + pinch.z * exp(-(1.0 - t) * (1.0 - t) * 90.0) + pinch.y * exp(-(t - 0.5) * (t - 0.5) * 110.0), 0.0, 1.0);
	q.xyz += (o + w * 0.30) * spread * mix(1.0, 0.30, tight) * (1.0 - own);
	q.y = max(q.y, least);
	if (walls > 1) {                                          // it bears them, none goes through
		float far = length(q.xz);
		float most = wall[walls - 1].x - 0.002;
		if (far > most) {
			q.xz *= most / far;
			far = most;
		}
		float up = wall[0].y;
		for (int i = 1; i < walls; i++) {
			vec2 a = wall[i - 1];
			vec2 b = wall[i];
			if (far > a.x) {
				up = mix(a.y, b.y, clamp((far - a.x) / max(b.x - a.x, 0.0005), 0.0, 1.0));
			}
		}
		q.y = max(q.y, up + 0.002);
	}
	for (int i = 0; i < lids; i++) {
		vec3 u = (lid[i] * vec4(q.xyz, 1.0)).xyz;
		float r = length(u.xz);
		float high = (u.y + 1.0 - 0.35 * r * r) / lid[i][1].y;      // over its lower side
		if (r < 1.0) {                                        // out of sight, also where the soup would let one see it
			q.w = high > -0.012 ? -9.0 : -1.0;
		}
		q.y -= clamp(high, 0.0, 0.005) * (1.0 - smoothstep(1.0, 1.25, r));
	}
	return q;
}
