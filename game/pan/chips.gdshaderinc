// Chopped food in a pan (see pan/chips.gd): the chips of a heap lie spread over the iron, each at its own place on the pan's inside.
// Tossed, every one flies a little differently and they come down like rain; stirred, they roll about and mix.
// Raw minced meat is still one lump: `apart` is 0 until somebody breaks it up.
uniform mat4 pan = mat4(1.0);           // where the pan is
uniform vec2 inner[6];                  // its inside as a line, from the middle to the rim: how far out, how high
uniform float fly = 0.0;                // seconds in the air. It runs back to 0 when they come down
uniform float stirred = 0.0;            // how much they have been mixed up, radians
uniform float low = 0.004;              // from the middle of the heap down to its underside
uniform float on_top = 0.0;             // how high that is over the iron: it lies on others
uniform float grit = 0.002;             // half as thick as a chip
uniform float packed = 0.0;             // 1: raw minced meat, all in one lump
uniform mat3 heap = mat3(1.0);          // how that lies in the food: its middle axis points up
uniform vec3 lump_size = vec3(0.03, 0.02, 0.03);      // how wide and high it is
uniform float count = 64.0;             // how many chips there are
uniform vec4 flesh : source_color = vec4(0.0);      // so small, a picture of its inside is only noise: one clear colour instead, and how much of it
uniform float bare = 0.0;               // 1: it was peeled, no scraps of dry skin in the pan
uniform vec3 petal = vec3(1.0);         // an onion comes apart in thin layers, that is no cube
varying flat float luck;                // some get more heat than others

float iron_at(float r) {
	for (int i = 0; i < 5; i++) {
		if (r < inner[i + 1].x) {
			return mix(inner[i].y, inner[i + 1].y, (r - inner[i].x) / (inner[i + 1].x - inner[i].x));
		}
	}
	return inner[5].y;
}

vec4 spun(vec3 axis, float a, vec4 q) {
	vec4 s = vec4(axis * sin(a * 0.5), cos(a * 0.5));
	return vec4(s.w * q.xyz + q.w * s.xyz + cross(s.xyz, q.xyz), s.w * q.w - dot(s.xyz, q.xyz));
}

// skin: 1 where it is the outside of the vegetable
vec3 chip_colour(vec3 c, float skin) {
	c = mix(c, flesh.rgb * (0.94 + 0.26 * fract(luck * 7.31)) * mix(0.82, 1.10, smoothstep(0.10, 0.45, flesh.g)), flesh.a * mix(1.0, bare, skin));
	return c;
}

float luck_of(float i) {
	return 0.60 + 0.80 * fract(i * 0.7548777 + 0.3);
}

// own: the middle of this chip where its row was in the slice, and its number
void chip_in_pan(inout vec3 v, inout vec3 n, mat4 model, int r, vec4 own_mid) {
	float i = floor(own_mid.w + 0.5);
	float k = fract(i * 0.6180340);
	float j = fract(i * 0.7548777 + 0.3);
	mat3 m = mat3(normalize(model[0].xyz), normalize(model[1].xyz), normalize(model[2].xyz));
	vec3 lump = m * (to_p[r].xyz + turned(to_q[r], own_mid.xyz - heart[r].xyz) - core);      // where it is while the heap holds together
	float o = sqrt((i + 0.5) / count);
	vec3 pressed = vec3(cos(i * 2.3999632) * o * lump_size.x, (fract(k * 3.7 + j) * (1.0 - 0.75 * o * o) - 0.42) * lump_size.y, sin(i * 2.3999632) * o * lump_size.z);
	lump = mix(lump, m * (heap * pressed), packed);
	vec3 mid = (model * vec4(core, 1.0)).xyz;
	mat3 b = mat3(pan);
	vec3 c = (mid - pan[3].xyz) * b;                        // the heap's middle, in the pan
	float a = i * 2.3999632 + k * 0.8 + stirred * (0.30 + 0.6 * (j - 0.5));
	float out_ = sqrt((i + 0.5) / count) * (0.80 + 0.4 * fract(k * 7.3 + stirred * 0.03));
	vec3 p = c;
	p.xz += vec2(cos(a), sin(a)) * out_ * far * (1.0 + fly * (0.8 + 2.4 * k));
	float most = inner[5].x - grit * 2.0;
	float l = length(p.xz);
	if (length(c.xz) < most && l > most) {
		p.xz *= most / l;
		l = most;
	}
	float rests = iron_at(l) + grit + on_top * (1.0 - smoothstep(0.35, 1.0, out_));
	float flies = c.y - low + grit + fly * (j - 0.38) * 0.75;
	p.y = length(c.xz) < most + 0.02 ? max(rests, mix(rests, flies, smoothstep(0.0, 0.05, fly))) : flies;
	vec3 off = mix(lump, pan[3].xyz + b * p - mid, apart);
	vec3 axis = normalize(vec3(k - 0.5, j - 0.45, fract(k * 5.3) - 0.5));
	vec4 q = spun(axis, stirred * (1.0 + 2.0 * k) * apart, to_q[r]);
	v = core + off * m + turned(q, (v - own_mid.xyz) * mix(vec3(1.0), petal, apart)) * shrink;
	n = turned(q, n);
}
