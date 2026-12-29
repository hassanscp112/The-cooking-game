// The swell, the same for everything that lies in it, rides on it or is hit by it. lands/sea/sea.gd fills all this in (sea.feed(material)) and knows the same numbers.
// It comes over the open sea from one side; two pictures of the shore (tools/art/lands/sea.py) say how deep each spot is, how much later the swell gets there
// than it would over open water, and how much of it is left. So the waves turn round headlands, run slower and stand up in the shallows, and a lagoon lies still.
uniform sampler2D sea_near : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D sea_far : filter_linear, repeat_disable, hint_default_black;
uniform float clock = 0.0;                                   // seconds
uniform vec2 comes = vec2(1.0, 0.0);                         // which way it runs (x, z)
uniform float high = 1.6;                                    // from hollow to crest, metres, on the open sea
uniform float long_ = 58.0;                                  // from crest to crest
uniform float sharp = 0.6;                                   // 0: round hills, 1: narrow crests and wide hollows
uniform float uneven = 0.55;                                 // how much smaller most waves are than the biggest, which come every seventh time or so
const vec4 PARTS = vec4(1.0, 0.61, 0.37, 0.22);               // four trains of waves: how long each is,
const vec4 MUCH = vec4(0.58, 0.22, 0.13, 0.07);               // how high,
const vec4 ASIDE = vec4(0.0, 0.31, -0.42, 0.62);              // and how far it runs aside of the first (radians)

/// what the shore's pictures say about a spot: how deep it is, metres to the shoreline (under 0: land), how late the swell is (metres), how much of it is left
vec4 shore_at(vec2 p) {
	vec2 n = abs(p) / 256.0;
	float e = max(n.x, n.y);
	vec4 a = vec4(0.0);
	if (e < 1.0) {
		a = textureLod(sea_near, (p / 512.0 + 0.5) * (512.0 / 513.0) + 0.5 / 513.0, 0.0);
	}
	if (e > 0.94) {
		a = mix(a, textureLod(sea_far, (p / 4096.0 + 0.5) * (512.0 / 513.0) + 0.5 / 513.0, 0.0), smoothstep(0.94, 0.995, e));
	}
	return a;
}

/// how the big ones and the small ones follow each other, 0 to 1
float sets(float along) {
	float k = TAU / long_;
	float g = k / 6.7;
	float speed = sqrt(9.81 * k) / k * 0.5;                    // a group of waves runs half as fast as its waves
	float a = sin(g * (along - speed * clock)) * 0.6 + sin(g * 0.37 * (along - speed * clock) + 1.7) * 0.4;
	return 1.0 - uneven * (0.5 - 0.5 * a);
}

/// where between two crests a spot is now: 0 a crest is just here, going up to 1 until the next
float since_crest(vec2 p, vec4 shore) {
	float k = TAU / long_;
	return fract((sqrt(9.81 * k) * clock - k * (dot(p, comes) + shore.z)) / TAU + 0.25);
}

/// how high the water stands (x) and how steep it is (y along x, z along z). fine: how many of the four trains, for a spot far away fewer. bend: how `late` changes along x and z
vec3 swell_at(vec2 p, vec4 shore, vec2 bend, float fine) {
	float along = dot(p, comes) + shore.z;
	float shoal = exp(-max(shore.x, 0.0) / (high * 1.5));      // where it gets shallow it stands up
	float amp = high * 0.5 * shore.w * sets(along) * (1.0 + 0.45 * shoal);
	float q = 1.0 + sharp * (1.0 + 1.1 * shoal);
	float mean = 1.0 - 0.25 * (q - 1.0) + 0.03 * (q - 1.0) * (q - 1.0);
	vec3 o = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		float on = clamp(fine - float(i), 0.0, 1.0);
		if (on <= 0.0) {
			break;
		}
		float k = TAU / (long_ * PARTS[i]);
		float c = cos(ASIDE[i]);
		float s = sin(ASIDE[i]);
		vec2 d = vec2(comes.x * c - comes.y * s, comes.x * s + comes.y * c);
		float f = k * (dot(p, d) + shore.z) - sqrt(9.81 * k) * clock + float(i) * 2.1;
		float w = 0.5 + 0.5 * sin(f);
		float a = amp * MUCH[i] / 0.58 * on;
		float z = pow(max(w, 1e-4), q - 1.0);
		o.x += a * (2.0 * z * w - mean);
		o.yz += a * q * z * cos(f) * k * (d + bend);
	}
	return o;
}
