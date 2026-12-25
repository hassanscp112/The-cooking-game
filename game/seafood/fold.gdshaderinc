// The carp that was cut along its back falls open like a book. Done here for every point, so it costs the phone nothing and is the same for everybody.
// The mesh is Carp_Fold from tools/art/make_fish.py: closed, belly on y 0, tail at +z. Its COLOR says how a point moves:
//   r: how far the inside is from the middle there (1 = 5 cm), g: which half (0 left, 0.5 the tail fin, 1 right), b: how high its hinge is (1 = 10 cm)
// slit: 0 closed .. 1.25 open all the way. The tail end is first, for that is where the knife goes in
// flat: 0 as it fell .. 1 pressed flat with the hand
// curl: 0 raw .. 1 cooked: it shrinks a little and its edges come up
const float FRONT = -0.21;
const float BODY = 0.324;
const float WIDE[16] = float[](0.0340, 0.0381, 0.0407, 0.0414, 0.0418, 0.0420, 0.0415, 0.0389, 0.0354, 0.0318, 0.0274, 0.0227, 0.0184, 0.0143, 0.0110, 0.0085);

float wide_at(float t) {
	float k = clamp(t, 0.0, 1.0) * 15.0;
	int i = int(min(k, 14.0));
	return mix(WIDE[i], WIDE[i + 1], k - float(i));
}

// cooked, its edges come up and it gets smaller
void curled(inout vec3 q, inout vec3 n, float curl) {
	float far = q.x / 0.16;
	q.y += curl * 0.034 * far * far;
	q.x *= 1.0 - 0.09 * curl;
	q.z *= 1.0 - 0.05 * curl;
	n = normalize(n - vec3(curl * 0.30 * far, 0.0, 0.0) * n.y);
}

void unfold(inout vec3 p, inout vec3 n, vec4 how, float slit, float flat_, float curl) {
	float t = clamp((p.z - FRONT) / BODY, 0.0, 1.0);
	float s = how.g * 2.0 - 1.0;
	bool tail = abs(s) < 0.5;
	if (tail) {
		s = 1.0;
	}
	float hinge = how.b * 0.10;
	float xi = how.r * 0.05;
	float d = p.x * s;
	float up = p.y - hinge;
	float go = smoothstep(0.0, 1.0, (slit - (1.0 - t) * 0.75) / 0.5);
	float a = go * mix(1.26, 1.5708, tail ? 1.0 : flat_);
	d = mix(d, (d - xi) * 0.90 + xi * 0.10, tail ? 0.0 : flat_);            // pressed: the hollow of the belly lies down, the meat gives a little
	up *= 1.0 + 0.05 * flat_;
	float co = cos(a);
	float si = sin(a);
	float rest = mix(hinge, tail ? 0.010 : wide_at(t) * mix(1.0, 0.92, flat_), si);
	vec3 q = vec3(s * (d * co + up * si), up * co - d * si + rest, p.z);
	if (go > 0.5) {
		if (up < -0.002 && !tail) {
			q.y -= 0.6 * rest * go;                                           // a fin under the belly stays under it
		}
		q.y = max(q.y, 0.0012);                                               // and all of them lie flat on the board
	}
	if (!tail && up < 0.001) {
		q.x -= s * 0.0006 * go;                                               // the two halves overlap a hair where they meet, or light dots show through
	}
	vec2 m = vec2(n.x * s, n.y);
	n = normalize(vec3(s * (m.x * co + m.y * si), m.y * co - m.x * si, n.z));
	curled(q, n, curl * go);
	p = q;
}
