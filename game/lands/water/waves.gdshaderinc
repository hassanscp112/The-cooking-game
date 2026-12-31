// The waves of the open water: many of them at once, each with its own length, height and way. lands/water/waves.gd works them out from the wind and hands them in (waves.feed(material)),
// and knows the same numbers, so whatever floats, flies over them or is hit by them rides on the very same ones.
// A bit of water does not travel: it goes round in circles, up with the crest and back in the hollow. `p` is always the place where it would lie in still water, and `carried` says where it is now.
const int MOST = 48;
uniform vec4 waves[MOST];                                    // how fast it turns along x and z (rad / m), how high from the middle (m), where in its turn it is now. The longest first
uniform int many = 0;
uniform float gather = 1.0;                                  // how far the water is pulled together under the crests: 0 round hills, 1 sharp ridges
uniform float tense = 0.1;                                   // how much the surface is squeezed and stretched on the whole (what `squeezed` gives, most of the time less than this)
uniform float breaks_at = 3.0;                               // so many times that much, and a crest falls over
uniform vec2 wind_to = vec2(1.0, 0.0);                       // which way the wind blows
uniform float wind = 6.0;                                    // m / s
uniform float clock = 0.0;                                   // seconds

/// where the bit of water that belongs to `p` is now, seen from there. least: waves shorter than this are left out (they fade in from there to twice as long)
vec3 carried(vec2 p, float least) {
	vec3 o = vec3(0.0);
	float most_k = TAU / max(least, 0.01);
	for (int i = 0; i < many; i++) {
		vec4 w = waves[i];
		float k = length(w.xy);
		if (k > most_k) {
			break;
		}
		float a = w.z * smoothstep(1.0, 0.5, k / most_k);
		float f = dot(w.xy, p) + w.w;
		o.y += a * cos(f);
		o.xz -= w.xy / k * (a * gather * sin(f));
	}
	return o;
}

/// how the surface leans there and how much it is squeezed. gives: the way it faces; tight: 0 at rest, over 0 squeezed; lost: how steep the waves are together that were left out
vec3 facing(vec2 p, float least, out float tight, out float lost) {
	vec2 h = vec2(0.0);
	vec3 j = vec3(0.0);
	lost = 0.0;
	float most_k = TAU / max(least, 0.01);
	for (int i = 0; i < many; i++) {
		vec4 w = waves[i];
		float k = length(w.xy);
		float on = smoothstep(1.0, 0.5, k / most_k);
		lost += (1.0 - on * on) * w.z * w.z * k * k * 0.5;
		if (on <= 0.0) {
			continue;
		}
		float f = dot(w.xy, p) + w.w;
		float a = w.z * on;
		h -= w.xy * (a * sin(f));
		vec2 d = w.xy / k;
		j += vec3(d.x * d.x, d.y * d.y, d.x * d.y) * (a * gather * k * cos(f));
	}
	lost = sqrt(lost);
	tight = j.x + j.y;
	float xx = 1.0 - j.x;
	float zz = 1.0 - j.y;
	return normalize(vec3(-(h.x * zz + h.y * j.z), max(xx * zz - j.z * j.z, 0.08), -(h.y * xx + h.x * j.z)));
}

/// how much the longer waves squeezed this very bit of water `ago` seconds ago, in shares of `tense`. Foam stays on the bit of water it was made on, so that is all one needs to know about it
float squeezed(vec2 p, float ago, float least) {
	float o = 0.0;
	float most_k = TAU / least;
	for (int i = 0; i < many; i++) {
		vec4 w = waves[i];
		float k = length(w.xy);
		if (k > most_k) {
			break;
		}
		o += w.z * k * cos(dot(w.xy, p) + w.w + sqrt(9.81 * k) * ago);
	}
	return o / tense;
}
