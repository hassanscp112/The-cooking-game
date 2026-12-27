// Minced beef on hot iron: raw and crumbly, it goes grey from below and from its edge, and what lay on the iron comes up as a dark crust.
// Round it a skirt of fried fat and crumbs, thin and full of holes.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
#include "patty.gdshaderinc"
#include "bite.gdshaderinc"
#include "res://kebab/mince.gdshaderinc"
#include "res://cooking/browning.gdshaderinc"
uniform vec2 heats = vec2(0.0);          // how far it is done from below and from above, 0..1 and over
uniform vec3 brown = vec3(0.0);          // underside, round the edge, top
uniform float dry = 0.0;                 // pressed out or left too long
uniform float juicy = 0.0;               // juice stands on its top
uniform float frying = 0.0;
uniform vec3 warmth = vec3(0.58, 0.33, 0.16);
varying vec3 p;
varying vec3 way;
varying float skirt;
varying float a_;

float speck(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float soft(vec2 q) {
	vec2 i = floor(q);
	vec2 u = fract(q);
	u = u * u * (3.0 - 2.0 * u);
	return mix(mix(speck(i), speck(i + vec2(1.0, 0.0)), u.x), mix(speck(i + vec2(0.0, 1.0)), speck(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	skirt = UV2.x;
	a_ = UV.x * 6.2831853;
	vec3 n;
	vec3 at = patty(UV, UV2.x, n);
	bite(at, n);
	VERTEX = at;
	NORMAL = n;
	p = VERTEX;
	way = NORMAL;
}

void fragment() {
	vec3 n = normalize(way);
	float round_ = length(p.xz) / broad;
	vec2 g = abs(n.y) > 0.62 ? p.xz : vec2(a_ * broad, p.y);
	g = (g + seed * 0.013) / 0.140;
	vec3 raw;
	vec3 done;
	float high_;
	mince(g, 0.5 + 0.5 * sin(p.x * 90.0 + seed) * sin(p.z * 90.0), raw, done, high_);
	if (skirt > 0.001) {
		// lace: a net with more and bigger holes the further out, brown at once
		vec2 q = p.xz * 460.0 + seed * 7.0;
		float net = soft(q) * 0.62 + soft(q * 2.1) * 0.38;
		float most = 0.80 - 0.42 * skirt - 0.16 * sin(a_ * 5.0 + seed * 2.0) * skirt;
		float there = smoothstep(0.04, 0.30, brown.x);
		if (net > most * mix(0.35, 1.0, there) || lace < 0.0005) {
			discard;
		}
		vec3 c = mix(vec3(0.62, 0.40, 0.17), vec3(0.50, 0.27, 0.10), net);
		float b = brown.x * 1.12 + 0.12 * skirt + 0.10 * (net - 0.4);
		c = browned(c, b, net);
		ALBEDO = c * (0.8 + 0.5 * net);
		SPECULAR = 0.26 * glaze(b, 0.4);
		ROUGHNESS = 0.48;
		IRRADIANCE = vec4(warmth, 1.0);
		NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	} else {
		// lumps as big as a fingertip and as a pea, and on them the strands
		vec2 q1 = p.xz * 88.0 + seed;
		vec2 q2 = p.xz * 215.0 - seed * 3.0;
		float l1 = soft(q1);
		float l2 = soft(q2);
		float lumps = l1 * 0.55 + l2 * 0.45;
		float at = clamp(p.y / max(tall, 0.001), 0.0, 1.0);
		float edge = smoothstep(0.50, 1.02, round_ + 0.16 * (lumps - 0.5));
		float lo = smoothstep(-0.10, 0.16, heats.x * 1.25 - at * (1.0 - 0.42 * edge) + 0.16 * (lumps - 0.5));
		float hi = smoothstep(-0.10, 0.16, heats.y * 1.25 - (1.0 - at) * (1.0 - 0.42 * edge) + 0.16 * (lumps - 0.5));
		float cooked = max(lo, hi);
		// which side of it: under, round the edge, on top
		float under = smoothstep(-0.25, -0.75, n.y);
		float over_ = smoothstep(0.25, 0.75, n.y);
		float b = brown.x * under + brown.z * over_ + brown.y * (1.0 - under - over_);
		b = max(b, brown.x * 0.95 * (1.0 - smoothstep(0.0, 0.0040, p.y)));             // the crust comes up round the lowest edge
		b = max(b, brown.z * 0.95 * smoothstep(tall - 0.0040, tall, p.y));
		float crust = smoothstep(0.08, 0.45, b);
		float plain = b;
		b += crust * ((lumps - 0.50) * 0.50 + 0.08 * smoothstep(0.78, 1.0, round_));       // ridges and the rim first, hollows stay light
		b = min(b, plain * 0.86 + 0.10);
		b -= 0.13 * smoothstep(0.35, 0.60, b) * (1.0 - smoothstep(0.78, 0.98, b));          // a good crust is brown for a long time before it is black
		raw *= 0.72 + 0.60 * lumps;
		done = mix(done, vec3(0.365, 0.218, 0.132) * (0.50 + 1.0 * lumps), 0.62);
		done = mix(done, vec3(dot(done, vec3(0.34))) * vec3(1.05, 0.94, 0.84), dry * 0.75);
		vec3 c = mix(raw, browned(done, max(b, 0.0), mix(0.5, high_, 0.35)) * (1.0 + 0.80 * crust * (1.0 - smoothstep(0.60, 0.92, b))), cooked);
		c *= mix(vec3(1.0), vec3(0.94, 1.24, 1.22), crust);                                // fried brown, not red
		// juice that comes up through it and stands there in beads
		float bead = 0.0;
		vec2 dome = vec2(0.0);
		if (juicy > 0.01 && over_ > 0.0) {
			vec2 cell = floor(p.xz * 205.0);
			float s = speck(cell + seed);
			float live = fract(TIME * (0.06 + 0.25 * frying) * (0.6 + s) + s * 7.0);
			dome = fract(p.xz * 205.0) - 0.5 - (vec2(speck(cell + 5.0), speck(cell + 11.0)) - 0.5) * 0.5;
			float big = (0.22 + 0.24 * fract(s * 31.0)) * smoothstep(0.0, 0.3, live) * (1.0 - smoothstep(0.88, 1.0, live));
			bead = step(1.0 - 0.20 * juicy, s) * (1.0 - smoothstep(0.55, 1.0, length(dome) / max(big, 0.05)));
			bead *= over_ * (1.0 - smoothstep(0.35, 0.6, brown.z));
			c = mix(c, c * mix(vec3(0.95, 0.60, 0.50), vec3(1.10, 0.92, 0.70), cooked), bead);      // clear: one sees the meat through it, and the light on it
			dome *= bead;
		}
		float wet = max(0.16 * (1.0 - cooked), juicy * 0.40 * over_);
		float shine = max(glaze(b, wet), bead);
		ALBEDO = c * mix(mix(0.88, 1.10, high_), mix(0.66, 1.14, smoothstep(0.30, 0.95, high_)), cooked) * mix(0.62, 1.0, smoothstep(0.0, 0.004, p.y + 0.004 * over_));
		SPECULAR = 0.60 * shine * smoothstep(0.42, 0.80, max(lumps * 0.75 + high_ * 0.35, bead));      // fat glistens on the ridges
		ROUGHNESS = mix(0.44, 0.27, max(bead, crust));
		float w = 0.9;
		vec2 up = vec2(soft(q1 + vec2(w, 0.0)) - l1, soft(q1 + vec2(0.0, w)) - l1) * 0.55 + vec2(soft(q2 + vec2(w, 0.0)) - l2, soft(q2 + vec2(0.0, w)) - l2) * 0.60;
		float e = 1.0 / 128.0;
		up += vec2(textureLod(grains, g + vec2(e, 0.0), 0.0).r - high_, textureLod(grains, g + vec2(0.0, e), 0.0).r - high_) * 0.30;
		up -= dome * 2.2;
		vec3 x = (VIEW_MATRIX * MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
		vec3 z = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
		NORMAL = normalize(NORMAL - (x * up.x + z * up.y) * mix(0.8, 1.25, crust));
		IRRADIANCE = vec4(warmth, 1.0);
	}
}
