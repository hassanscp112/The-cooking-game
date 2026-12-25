// One leaf (or an onion shell) and the filling in it, from flat on the board to a finished roll. Nothing is swapped on the way: the same
// leaf is folded over at the sides and rolled up by as much as the hand has pushed.
//
// INSTANCE_CUSTOM: x how far it is rolled, 0 flat .. 1 all of it, more: tighter; y how thick the filling is (radius, in 5 cm); z which leaf and
// a number of its own; w how far it is laid down, 0 still in the hand .. 1 lying
// COLOR (of the instance): r cooked, g burnt, b burst, a shiny with sauce

const float LONG = 0.165;         // from the stalk to the tip, metres
const float WIDE = 0.172;
const float HALF = 0.053;         // the finished roll is twice as long
const float SKIN = 0.0016;        // one layer more in the roll
const float FILLS_AT = 0.045;     // where the filling lies, from the stalk

float girth(float fat, float s) {
	float r = max(fat * 0.05, 0.0035);
	return r + SKIN * (0.7 + 1.3 * clamp(s, 0.0, 1.0)) - 0.10 * r * clamp((s - 1.0) * 3.0, 0.0, 1.0);
}

// `p`: x across, y how far from the stalk. Gives the place, z is up; `n` the way out
vec3 wrapped(vec2 p, float s, float fat, float seed, out vec3 n, out float over) {
	float r = max(fat * 0.05, 0.0035);
	float R = girth(fat, s);
	float go = clamp(s, 0.0, 1.0) * LONG;
	float x = p.x;
	float up = 0.0;
	n = vec3(0.0, 0.0, 1.0);
	// the sides come in
	float fold = smoothstep(0.10, 0.44, s - 0.05 * fract(seed * 3.7)) * 3.05;
	float out_ = abs(x) - HALF;
	float hump = sqrt(max(0.0, r * r - (p.y - FILLS_AT) * (p.y - FILLS_AT)));
	over = 0.0;
	if (out_ > 0.0) {
		float side = sign(x);
		x = side * (HALF + out_ * cos(fold));
		up = out_ * sin(fold) + SKIN * smoothstep(1.5, 3.0, fold);
		n = normalize(vec3(-side * sin(fold), 0.0, cos(fold)));
		over = smoothstep(2.0, 3.0, fold);
		up += over * hump * 2.0 * step(go, p.y) * smoothstep(HALF + 0.004, HALF - 0.012, abs(x));
	}
	if (p.y >= go) {                                       // still flat: leaves are never quite flat
		float w = 1.0 - smoothstep(0.0, 0.5, s);
		up += w * (0.0016 + 0.0016 * sin(p.x * 60.0 + seed * 20.0) * sin(p.y * 48.0 + seed * 9.0) + 0.05 * pow(length(p - vec2(0.0, LONG * 0.5)) / LONG, 4.0));
		return vec3(x, p.y, up);
	}
	float d = go - p.y;
	float a = d / R;
	float q = max(R - SKIN * a / 6.283 - up * 0.6, 0.001);
	n = vec3(n.x * 0.5 * over, -sin(a), -cos(a));
	float pinch = smoothstep(HALF * 0.55, HALF * 1.02, abs(x));   // it gets thinner towards its ends
	q *= 1.0 - 0.30 * pinch * pinch;
	n = normalize(n + vec3(sign(x) * 0.55 * pinch, 0.0, 0.0));
	return vec3(x, go - sin(a) * q, R - cos(a) * q);
}
