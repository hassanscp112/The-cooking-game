// The carp that was cut along its back falls open like a book, and over the fire its meat puffs up. Done here for every point, so it costs the
// phone nothing and is the same for everybody.
// The mesh is Carp_Fold from tools/art/make_fish.py: closed, belly on y 0, tail at +z. Its COLOR says how a point moves:
//   r: how far the inside is from the middle there (1 = 5 cm), g: which half (0 left, 0.5 the tail fin, 1 right), b: how high its hinge is (1 = 10 cm)
// slit: 0 closed .. 1.25 open all the way. The tail end is first, for that is where the knife goes in
// flat: 0 as it fell .. 1 pressed flat with the hand
// curl: 0 raw .. 1 cooked: it shrinks a little and its edges come up
const float FRONT = -0.21;
const float BODY = 0.324;
const float WIDE[16] = float[](0.0340, 0.0381, 0.0407, 0.0414, 0.0418, 0.0420, 0.0415, 0.0389, 0.0354, 0.0318, 0.0274, 0.0227, 0.0184, 0.0143, 0.0110, 0.0085);
const float HIGHS[16] = float[](0.1380, 0.1496, 0.1561, 0.1585, 0.1598, 0.1593, 0.1544, 0.1470, 0.1385, 0.1267, 0.1129, 0.0985, 0.0817, 0.0691, 0.0610, 0.0560);
const float PUFF = 0.042;                                             // carp_high.png: r 1 is so high
const float FLAKE = 0.009;                                            // and g 1

uniform sampler2D high : filter_linear, repeat_disable;             // r: puffs of meat, g: flakes, crust and blisters, b: where it chars first
uniform sampler2D fire : filter_linear, repeat_disable;             // r: brown / 1.25, g: wet, b: done / 2, a: eaten

uniform sampler2D coat : filter_linear, repeat_disable;             // the sauce, see coat.gd. Upper half r, g, b and millimetres / 8, lower half r: dried / 2, g: pulpy
uniform float coated = 0.0;

float wide_at(float t) {
	float k = clamp(t, 0.0, 1.0) * 15.0;
	int i = int(min(k, 14.0));
	return mix(WIDE[i], WIDE[i + 1], k - float(i));
}

float high_at(float t) {
	float k = clamp(t, 0.0, 1.0) * 15.0;
	int i = int(min(k, 14.0));
	return mix(HIGHS[i], HIGHS[i + 1], k - float(i));
}

// cooked, its edges come up and it gets smaller
void curled(inout vec3 q, inout vec3 n, float curl) {
	float far = q.x / 0.16;
	q.y += curl * 0.022 * far * far;
	q.x *= 1.0 - 0.09 * curl;
	q.z *= 1.0 - 0.05 * curl;
	n = normalize(n - vec3(curl * 0.20 * far, 0.0, 0.0) * n.y);
}

// the same place on the map of the sauce
vec2 on_coat(vec2 at) {
	return vec2(at.x, clamp((at.y - 0.5) * 2.0 * high_at(at.x) / 0.330 + 0.5, 0.008, 0.992) * 0.5);
}

// `at`: a place on the pictures of the open fish. How high its meat stands there, metres
float stands(vec2 at) {
	vec4 f = textureLod(fire, vec2(clamp(at.x, 0.021, 0.979), clamp(at.y, 0.042, 0.968) * 0.5), 0.0);
	vec3 h = textureLod(high, at, 0.0).rgb;
	float cooked = smoothstep(0.12, 0.50, f.b);
	float sauce = coated > 0.5 ? textureLod(coat, on_coat(at), 0.0).a * 0.008 : 0.0;
	return (h.r * PUFF * (0.30 + 0.70 * cooked) + h.g * (FLAKE * (0.10 + 0.90 * cooked) * (1.0 - smoothstep(0.0008, 0.0040, sauce) * 0.75)) + sauce) * (1.0 - f.a);
}

// Its meat puffs up, and its edge gets ragged. `u`: the UV of the point, p: where it lies in the open fish
void puffed(inout vec3 p, vec2 u, float open, out vec2 at) {
	float s = p.x < 0.0 ? -1.0 : 1.0;
	float t = clamp((p.z - FRONT) / BODY, 0.0, 1.0);
	float v = clamp(abs(p.x) / (high_at(t) * 1.05), 0.0, 1.0);
	float top = wide_at(t) * 0.9;
	float up = 0.0;
	bool fin = false;
	at = vec2(t, 0.5 + 0.5 * s * v);
	if (u.x > 1.0) {
		at = u - vec2(1.0, 0.0);
		up = 1.0;
	} else if (u.x < 0.0) {
		up = clamp(p.y / top, 0.0, 1.0);
	} else {
		fin = u.x > 0.5 && u.y > 0.5;
		if (!fin) {
			at = vec2(u.x, 0.5 + 0.5 * s * clamp(1.0 - (u.y * 256.0 - 2.0) / 124.0, 0.0, 1.0));
		}
	}
	v = abs(at.y - 0.5) * 2.0;
	vec4 f = textureLod(fire, vec2(clamp(at.x, 0.021, 0.979), clamp(at.y, 0.042, 0.968) * 0.5), 0.0);
	float cooked = smoothstep(0.12, 0.55, f.b);
	if (!fin) {
		p.y += (stands(at) - (p.y - 0.005) * f.a * 0.86) * up * open;
		float a = at.x * 40.0 + s * 2.0;
		float rag = 0.0045 * sin(a) + 0.0034 * sin(a * 2.3 + 1.0) + 0.0030 * sin(a * 0.57 + 2.0) - 0.002;
		p.x += s * rag * smoothstep(0.55, 1.0, v) * open * (0.35 + 0.65 * cooked);
		p.z += rag * 1.5 * smoothstep(0.12, 0.0, at.x) * open * (0.35 + 0.65 * cooked);
	}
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
	float v = clamp(up / high_at(t), 0.0, 1.0);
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
	if (!tail) {                                                              // where its head was cut off the meat draws back in the middle, and its shoulders are round
		float front = 1.0 - clamp(t / 0.30, 0.0, 1.0);
		q.z += go * (0.036 * pow(1.0 - v, 1.3) + 0.030 * pow(v, 5.0) + 0.006 * sin(s * v * 9.0)) * front * front;
	}
	if (!tail && up < 0.001) {
		q.x -= s * 0.0006 * go;                                               // the two halves overlap a hair where they meet, or light dots show through
	}
	vec2 m = vec2(n.x * s, n.y);
	n = normalize(vec3(s * (m.x * co + m.y * si), m.y * co - m.x * si, n.z));
	p = q;
}
