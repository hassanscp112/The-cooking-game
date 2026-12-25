// Noodles. Every strand is a flat ribbon that always faces you and is lit as if it were round. It follows two of the soft strings that
// strands.gd moves (a small picture: one row for each string), somewhere between them. Drawn after the ink: something this thin would be all outline.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled, depth_draw_always, shadows_disabled;

uniform sampler2D guides : filter_nearest, repeat_disable;      // xyz: place, w: how deep under the soup (below 0: over it)
uniform int points = 17;
uniform int live = 12;                 // so many strings are in use
uniform float drawn = 72.0;            // so many strands
uniform float thick = 0.003;           // metres across
uniform float flat_ = 1.0;             // cut noodles are wider than thick
uniform float spread = 0.012;          // how far the strands stand from their strings
uniform vec3 pinch = vec3(0.0);        // held together at its start, its middle, its end: 0..1
uniform vec3 colour : source_color = vec3(0.84, 0.76, 0.58);
uniform float flour = 0.0;             // dry flour on it
uniform float wet = 0.0;               // it shines
uniform float clear = 0.0;             // cooked: light goes through
uniform vec3 soup : source_color = vec3(0.6, 0.68, 0.66);
uniform float cloud = 0.3;             // of that soup
uniform float lit = 0.0;               // somebody aims at it
uniform float torn = 0.0;              // this share of the strands has snapped
uniform float gone = 0.0;              // eaten from the ends
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);

varying vec3 side_;
varying vec3 to_eye;
varying float across;
varying float seed;
varying float shade;
varying float round_;
varying float deep;
varying float run;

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

void vertex() {
	float t = UV.y;
	seed = COLOR.a;
	float n = floor(UV2.y + 0.5);
	int g1 = int(UV2.x + 0.5) % live;
	int g2 = (int(UV2.x + 0.5) + 2) % live;
	if (live < 3) {
		g2 = g1;
	}
	float gap = step(fract(seed * 17.31), torn) * 0.10;
	float mid = abs(t - 0.5);
	vec3 d1;
	vec3 d2;
	vec4 a = along(g1, t, d1);
	vec4 b = along(g2, t, d2);
	float m = fract(seed * 7.13) * 0.8;
	vec4 q = mix(a, b, m);
	vec3 d = mix(d1, d2, m);
	vec3 o = COLOR.rgb * 2.0 - 1.0;
	vec3 w = vec3(sin(t * 11.0 + seed * 40.0), sin(t * 8.0 + seed * 77.0), sin(t * 9.5 + seed * 121.0));
	float tight = clamp(pinch.x * exp(-t * t * 90.0) + pinch.z * exp(-(1.0 - t) * (1.0 - t) * 90.0) + pinch.y * exp(-(t - 0.5) * (t - 0.5) * 110.0), 0.0, 1.0);
	vec3 off = (o + w * 0.30) * spread * mix(1.0, 0.30, tight);
	vec3 p = (MODEL_MATRIX * vec4(q.xyz + off, 1.0)).xyz;
	d = mat3(MODEL_MATRIX) * d;
	deep = q.w > -0.5 ? q.w - off.y : -1.0;
	vec3 eye = CAMERA_POSITION_WORLD - p;
	float far = max(length(eye), 0.05);
	to_eye = eye / far;
	if (deep > 0.0) {                                       // under the soup: seen through its top, which itself hides nothing it has drawn
		p.y += deep * 0.96 + 0.0022;
	}
	d = length(d) > 1e-6 ? normalize(d) : vec3(1.0, 0.0, 0.0);
	vec3 s = cross(d, to_eye);
	side_ = length(s) > 0.02 ? normalize(s) : normalize(cross(vec3(0.0, 1.0, 0.0), to_eye));
	float px = abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / far;      // small pixels for a metre
	float half_ = thick * 0.5 * mix(1.0, flat_, 0.6);
	round_ = smoothstep(1.4, 3.6, half_ * 2.0 * px);
	half_ = max(half_, 0.52 / px);                          // never thinner than one of them
	half_ *= step(n + 0.5, drawn) * step(gap, mid);
	across = UV.x;
	shade = clamp(0.62 + 0.38 * dot(o, to_eye) + 0.10 * o.y, 0.0, 1.0);
	run = t;
	VERTEX = p + side_ * UV.x * half_;
	NORMAL = to_eye;
}

void fragment() {
	float x = across * mix(0.35, 0.96, round_);
	vec3 n = normalize(side_ * x + to_eye * sqrt(max(1.0 - x * x, 0.0)));
	vec3 c = colour * colour * (0.72 + 0.28 * colour);
	c *= 0.90 + 0.20 * fract(seed * 91.7);                    // no two are quite the same
	float dust = flour * smoothstep(0.35, 0.75, fract(sin(floor(run * 60.0) * 12.9 + seed * 430.0) * 437.5));
	c = mix(c, vec3(0.62, 0.58, 0.50), dust * 0.55);
	c *= mix(0.34, 1.0, shade);
	c *= mix(1.0, 0.62, round_ * smoothstep(0.62, 1.0, abs(across)));      // a dark edge where one is wide enough to have one
	float veil = 0.0;
	if (deep > 0.0) {
		veil = 1.0 - exp(-deep / mix(0.045, 0.007, clamp(cloud * 1.4, 0.0, 1.0)));
		if (veil > 0.90) {
			discard;
		}
		c = mix(c * 0.85, soup * soup, veil);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c;
	float above = 1.0 - step(0.0, deep) * 0.6;
	float glint = smoothstep(0.86, 0.99, dot(n, normalize(to_eye + vec3(0.0, 1.1, 0.0)))) * (0.35 + 0.65 * fract(seed * 31.0 + run * 3.0));
	EMISSION = lamp * glint * wet * 0.26 * above + c * (0.05 + 0.13 * clear) + c * lit * 0.9;
	ALPHA = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.55 + 0.45, 0.0, 1.0) / PI;
}
