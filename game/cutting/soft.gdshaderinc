// A food that cooking has made limp: it sinks down, its edges hang, it lies over whatever is under it, and at last it runs out flat.
// How far is worked out in cooking/nature.gd; Food.wear() says it here. Nothing of this changes `place`, so a cut still shows what was there.
uniform vec3 worn = vec3(1.0, 1.0, 0.0);        // how wide and how high it is now, 1 as it was cut, and how ragged its outline is
uniform vec4 slump = vec4(0.0, 1.0, 0.0, 0.0);  // xyz: the axis it sank down along, w: 0 firm .. 1 like a wet cloth
uniform vec3 slump_at = vec3(0.0);              // its middle
uniform vec2 slump_size = vec2(0.01, 0.02);     // half as high, and how far it reaches to its side
uniform float own_luck = 0.0;                   // no two are alike
uniform float bed_on = 0.0;                     // it lies in a pan: 1 down on it, 0 it flies
uniform mat4 bed = mat4(1.0);                   // where that is
uniform vec2 bed_line[6];                       // its inside from the middle out: how far, how high
uniform vec4 bumps[6];                          // what else it lies on: x, z, how wide, how high its top is
uniform float rings = 0.0;                      // its rings have slid apart, 0 to 1, see cutting/rings.gd
uniform float curled = 0.0;                     // a slice that bends up like a saucer, metres at its edge

float bed_at(vec2 p) {
	float r = length(p);
	float y = bed_line[5].y;
	for (int i = 0; i < 5; i++) {
		if (r < bed_line[i + 1].x) {
			y = mix(bed_line[i].y, bed_line[i + 1].y, (r - bed_line[i].x) / max(bed_line[i + 1].x - bed_line[i].x, 0.0001));
			break;
		}
	}
	float top = y;
	for (int i = 0; i < 6; i++) {
		if (bumps[i].z > 0.0) {
			float d = distance(p, bumps[i].xy) / bumps[i].z;
			top = max(top, mix(y, bumps[i].w, 1.0 - smoothstep(0.62, 1.12, d)));
		}
	}
	return top;
}

void soften(inout vec3 v, inout vec3 n, mat4 model, float ring, float wilt) {
	if (worn.x == 1.0 && worn.y == 1.0 && slump.w <= 0.0 && curled == 0.0) {
		return;
	}
	mat3 turn = mat3(normalize(model[0].xyz), normalize(model[1].xyz), normalize(model[2].xyz));
	vec3 up = vec3(0.0, 1.0, 0.0) * turn;
	vec3 a = slump.xyz * (dot(slump.xyz, up) < 0.0 ? -1.0 : 1.0);
	vec3 d = v - slump_at;
	float h = dot(d, a);
	vec3 side = (d - a * h) * worn.x;
	h *= worn.y;
	float na = dot(n, a);
	n = normalize((n - a * na) / worn.x + a * na / worn.y);
	float r = length(side);
	vec3 out_ = side / max(r, 0.00001);
	float far = r / slump_size.y;
	float s = slump.w;
	float t = clamp(h / slump_size.x * 0.5 + 0.5, 0.0, 1.0);                         // 0 at its foot, 1 on top
	float rim = smoothstep(0.45, 1.05, far);
	if (s > 0.0 || worn.z > 0.0) {
		float x = dot(place, vec3(0.62, 0.31, 0.72));
		float z = dot(place, vec3(-0.70, 0.22, 0.68));
		float wave = sin(x * 170.0 + own_luck) * 0.5 + sin(z * 205.0 - own_luck * 2.0 + 1.3 * sin(x * 90.0)) * 0.5;
		float fine_ = sin(x * 430.0 + own_luck * 3.0) * sin(z * 390.0 - own_luck);
		float sunk = rim * (0.30 + 0.45 * worn.z) * s;
		h = mix(h, -slump_size.x, sunk * t);                                         // the edge on top hangs down
		h += slump_size.x * (0.20 * wave + 0.10 * fine_) * s * t * (1.0 - 0.7 * rim); // and it is no board any more
		side *= 1.0 + s * (0.10 * (1.0 - t) - 0.04) + worn.z * rim * (0.17 * wave + 0.08 * fine_) + s * 0.05 * wave * rim;
		n = normalize(n + out_ * sunk * t * 0.9 * max(na, 0.0) + (out_.yzx * wave * 0.10 + out_.zxy * fine_ * 0.10) * s);
	}
	if (ring > 0.5 && rings > 0.0) {                                                 // each goes its own way, and bends out of round
		float k = fract(ring * 0.6180340 + own_luck * 0.37);
		float w = ring * 2.3999632 + own_luck;
		vec3 t1 = normalize(cross(slump.xyz, vec3(0.31, 0.17, 0.93)));
		vec3 t2 = cross(slump.xyz, t1);
		vec3 go = t1 * cos(w) + t2 * sin(w);
		float along = dot(side, go);
		side += go * along * rings * (0.10 + 0.22 * k) - (side - go * along) * rings * 0.14 * k;
		side += go * slump_size.y * rings * (0.10 + 0.42 * k * (0.4 + 0.12 * ring));
		h += slump_size.x * rings * 1.5 * fract(ring * 0.38 + 0.2) + along * rings * 0.10 * (k - 0.5);
	}
	if (wilt > 0.0) {                                                                // leaves: they fold and lie in a wet heap
		vec3 w = place * 105.0 + own_luck;
		vec3 fold = vec3(sin(w.y + 1.7 * sin(w.z)), sin(w.z + 1.7 * sin(w.x)), sin(w.x + 1.7 * sin(w.y)));
		side += (fold - a * dot(fold, a)) * 0.0065 * wilt;
		h += dot(fold.zxy, vec3(0.6)) * 0.0045 * wilt * (0.3 + t);
		n = normalize(n + fold.yzx * 0.55 * wilt);
	}
	h += curled * far * far * (dot(slump.xyz, a) > 0.0 ? 1.0 : -1.0);
	v = slump_at + side + a * h;
	if (bed_on > 0.0 && s > 0.0) {
		mat3 b = mat3(bed);
		vec3 mid = model[3].xyz;
		vec3 w = (mid + turn * v - bed[3].xyz) * b;
		float away = length(w.xz);
		float most = bed_line[5].x - 0.004;
		if (away > most - 0.02) {                                                    // it doesn't run over the rim, it gathers there
			float over_ = away - most + 0.02;
			w.xz *= mix(1.0, (most - 0.02 + 0.02 * over_ / (over_ + 0.02)) / away, bed_on * step(length(mid - bed[3].xyz), bed_line[5].x));
		}
		float g = bed_at(w.xz);
		vec2 e = vec2(0.004, 0.0);
		vec3 slope = vec3(g - bed_at(w.xz + e.xy), 0.004, g - bed_at(w.xz + e.yx)) / 0.004;
		float lain = bed_on * smoothstep(0.10, 0.65, s);
		w.y = mix(w.y, g + h + slump_size.x, lain);
		v = (bed[3].xyz + b * w - mid) * turn;
		vec3 wn = (turn * n) * b;
		float flat_ = dot(turn * a, b[1]);
		wn = normalize(mix(wn, normalize((turn * (n - a * dot(n, a))) * b + normalize(slope) * dot(n, a) * sign(flat_)), lain));
		n = (b * wn) * turn;
	}
}
