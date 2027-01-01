// The roll of stacked slices on its spit. Its shape is a small picture: one row of dots along the roll for every direction round it, so a knife only
// changes a few numbers and the phone's graphics chip builds the shape. The slices, their frilly edges and the gaps between them are drawn here.
// Its axis is Z. UV: which ring, which spoke. UV2.x: 0 the outside, 1 a rim of the flat ends, 2 their middle.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

#include "flesh.gdshaderinc"
uniform sampler2D shape : filter_nearest, repeat_disable;       // r: how far from the middle, metres. g: 1 where a knife has just made it smooth
uniform sampler2D skin : filter_linear, repeat_disable;         // r: brown / 1.25, g: wet, b: fat on it, a: how deep it is done / DEEP
uniform sampler2D kinds : filter_nearest, repeat_disable;       // one dot for every slice: its kind / 2
uniform int rings = 56;
uniform int spokes = 64;
uniform float slices = 96.0;             // so many fit
uniform float full = 96.0;               // so many are on it
uniform float gone = 0.0;                // so many have left it from below: the others keep their looks
uniform float thick = 0.00625;           // one slice, metres
uniform float wide = 0.145;
uniform float bar = 0.017;
uniform float deep = 0.02;
uniform vec3 to_fire = vec3(0.0, -1.0, 0.0);                     // in the world
uniform float hot = 0.0;                 // how hot the fire is
uniform float bulge = 0.0;               // slices are just being pressed on: its end gives way to the sides
uniform sampler2D moves : filter_nearest, repeat_disable;       // what a push does to every ring: r where it goes, g how much wider it gets, b how wide it ought to be
uniform float gives = 0.0;               // and so far that has come
uniform float push = 0.0;                // metres its end goes down under somebody's hands just now

varying vec2 at;                         // metres along the roll, and which spoke
varying float far;                       // metres from the middle
varying float cap;
varying float rim_;                      // metres from the middle to the outside here
varying vec2 disc;
varying float smooth_;
varying vec3 out_;

float long_() {
	return full * thick;
}

vec4 cell(int i, int k) {
	return texelFetch(shape, ivec2(clamp(i, 0, rings - 1), (k + spokes) % spokes), 0);
}

float gap() {
	return slices * thick / float(rings - 1);
}

vec3 place(int i, int k) {
	int last = int(ceil(long_() / gap() - 0.01));
	float a = 6.2831853 * float(k) / float(spokes);
	i = clamp(i, 0, last);
	float wide_ = cell(i, k).r;
	float z = min(float(i) * gap(), long_());
	float end = long_();
	if (gives > 0.0) {
		vec3 m = texelFetch(moves, ivec2(i, 0), 0).rgb;
		wide_ = mix(wide_, mix(wide_ * m.g, m.b, 0.45), gives);              // 0.45: EVEN in roll.gd
		z = mix(z, m.r, gives);
		end = mix(end, texelFetch(moves, ivec2(last, 0), 0).r, gives);
	}
	float soft = smoothstep(end - 0.16, end, z);                             // the newest meat gives way under the hands
	return vec3(vec2(cos(a), sin(a)) * wide_ * (1.0 + push * 2.6 * soft * (1.0 - soft * 0.5)), z - push * soft);
}

void vertex() {
	int i = int(UV.x + 0.5);
	int k = int(UV.y + 0.5);
	int last = int(ceil(long_() / gap() - 0.01));
	float half_ = slices * thick * 0.5;
	vec3 p = place(i, k);
	cap = UV2.x;
	float a = 6.2831853 * float(k) / float(spokes);
	vec2 way = vec2(cos(a), sin(a));
	if (cap > 0.5) {
		if (i > 0) p = place(last, k);
		if (cap > 1.5) p.xy = way * bar;
		NORMAL = vec3(0.0, 0.0, i > 0 ? 1.0 : -1.0);
	} else {
		vec3 n = cross(place(i, k + 1) - place(i, k - 1), place(min(i + 1, last), k) - place(i - 1, k));
		NORMAL = dot(n, n) > 1e-14 ? normalize(n) : vec3(way, 0.0);
	}
	p.xy *= 1.0 + 0.09 * bulge * smoothstep(0.075, 0.0, long_() - p.z) * step(0.03, length(p.xy));
	rim_ = length(place(i > 0 ? last : 0, k).xy);
	disc = p.xy;
	far = length(p.xy);
	at = vec2(min(float(cap > 0.5 ? (i > 0 ? last : 0) : min(i, last)) * gap(), long_()), UV.y);      // where this meat was before anybody pushed
	smooth_ = cell(i, k).g;
	VERTEX = p - vec3(0.0, 0.0, half_);
	out_ = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float turn = at.y / float(spokes);
	vec2 uv = cap > 0.5 ? disc / 0.24 : vec2(at.x / 0.24, turn * 4.0);
	vec3 g = texture(flesh, uv).rgb;
	vec4 laid = vec4(1.0, 0.5, 0.0, 0.0);
	vec2 across = vec2(0.0);
	if (cap > 0.5) {                                                                // the flat end: folded slices round the iron
		laid = laid_round(disc, at.x > full * thick * 0.5 ? floor(full + gone) * 0.37 + 5.0 : 2.0, across);      // new slices, a new end. The one behind stays
		g = texture(flesh, vec2(across.x, across.y * 0.62) / 0.60 + laid.y).rgb;       // its fibres go round with it
		g = mix(vec3(0.5), g, vec3(0.60, 0.66, 0.6));                                // and no bright grain in it, else it looks like wood
	}
	// the slices don't lie quite flat, and none is as thick as the next
	float a = turn * 6.2831853;
	float s = at.x / thick + gone;
	s += 0.75 * sin(a * 2.0 + s * 0.11) + 0.45 * sin(a * 5.0 - s * 0.23 + 1.0) + 0.40 * (g.b - 0.5) + 0.42 * sin(s * 1.9) + 0.30 * sin(s * 0.73 + 2.0);
	if (cap > 0.5) s = gone + (at.x < full * thick * 0.5 ? 0.5 : full - 0.5);           // one whole slice
	float line = clamp(floor(s), gone, gone + full - 1.0);
	float f = clamp(s - line, 0.0, 1.0);
	float own = some(line);
	float round_about = a * far;                                                   // metres round the roll
	float frill = along(line, round_about * 38.0) * 0.65 + along(line + 200.0, round_about * 95.0) * 0.35;       // how far this slice sticks out here
	float dome = 1.0 - pow(abs(f * 2.0 - 1.0), 6.0);                                 // they are pressed together: only a fine crease is left between two
	float flat_ = max(smooth_, step(0.5, cap));
	float high = mix((0.35 + 0.65 * dome) * (0.66 + 0.34 * frill) * (0.84 + 0.16 * g.r), 0.62 + 0.26 * g.r + 0.12 * dome, flat_ * 0.85);
	float which = line;
	if (cap > 0.5) which = clamp(line + (line - gone > 1.0 ? -1.0 : 1.0) * floor(laid.y * 7.99), gone, gone + full - 1.0);        // what lies folded there are the last few slices
	float kind = floor(texelFetch(kinds, ivec2(int(which - gone), 0), 0).r * 2.0 + 0.5);
	if (cap > 0.5) {
		own = mix(0.15, 0.95, laid.y);
		high = 0.70 + 0.16 * (g.r - 0.5);
	}
	vec3 raw;
	vec3 done;
	meat_of(kind, own, g, step(cap, 0.5), raw, done);

	// crisp borders where a knife went, although there are only few dots: they are read a little askew and with steep steps between them
	vec2 size = vec2(float(rings), float(spokes));
	vec2 q = vec2(at.x / (slices * thick) * (size.x - 1.0), at.y) + (vec2(g.r, g.b) - 0.5) * vec2(0.5, 0.7);
	vec2 c0 = floor(q);
	vec2 w = smoothstep(0.25, 0.75, q - c0);
	ivec2 i0 = ivec2(c0);
	int kk = spokes;
	int ir = clamp(i0.x, 0, rings - 1);
	int ir1 = clamp(i0.x + 1, 0, rings - 1);
	vec4 z = mix(mix(texelFetch(skin, ivec2(ir, (i0.y + kk) % kk), 0), texelFetch(skin, ivec2(ir1, (i0.y + kk) % kk), 0), w.x),
			mix(texelFetch(skin, ivec2(ir, (i0.y + 1 + kk) % kk), 0), texelFetch(skin, ivec2(ir1, (i0.y + 1 + kk) % kk), 0), w.x), w.y);
	float brown = z.r * 1.25;
	float into = z.a * deep;
	float brown_there = brown;
	if (cap > 0.5) {                                                                // the flat ends brown only at their rim
		float in_ = rim_ - far - 0.014 * (laid.y - 0.5) - 0.006 * sin(turn * 75.4 + laid.y * 6.0);
		brown = min(brown * 1.15, max(brown, 0.95)) * smoothstep(0.042, 0.010, in_);
		into *= smoothstep(0.046, 0.016, in_);
	}
	float cooked = smoothstep(0.0, 0.004, into + (g.r - 0.5) * 0.0015);
	brown += (high - 0.62) * 0.30 * smoothstep(0.05, 0.45, brown);                  // edges that stick out are crisp first
	brown += (texture(flesh, uv * 0.21 + 0.37).b - 0.5) * 0.55 * smoothstep(0.10, 0.45, brown) * step(cap, 0.5);      // never browned the same all over
	vec3 c = crust(kind, done, brown, g);
	if (cap > 0.5) {                                                                // warm through already, and stained unevenly by the marinade
		raw = mix(raw, done * vec3(0.92, 0.74, 0.60), smoothstep(0.0, 0.5, brown_there) * (kind < 0.5 ? 0.62 : 0.45));
		raw *= mix(vec3(1.0), vec3(0.98, 0.76, 0.58), smoothstep(0.35, 0.70, g.b + 0.10 * sin(across.x * 160.0 + 3.0 * sin(across.y * 70.0))) * 0.8);
	}
	c = mix(raw, c, cooked);
	if (cap > 0.5) {                                                                // marinade has run together between them, and every fold is round at its edge
		float seam = smoothstep(0.0, mix(0.0035, 0.0105, smoothstep(0.35, 0.75, along(7.0, (disc.x + disc.y * 1.7) * 34.0))), laid.x);
		c *= mix(0.76, 1.20, laid.y) * mix(0.94, 1.05, smoothstep(0.30, 0.70, g.r)) * mix(1.0, 0.72, smoothstep(0.010, 0.002, rim_ - far) * smoothstep(0.1, 0.5, brown));
		c *= mix(vec3(0.42, 0.26, 0.20), vec3(1.0), seam) * mix(1.18, 0.90, smoothstep(0.004, 0.022, laid.x)) * mix(0.86, 1.12, g.b);
	}
	float gap_ = smoothstep(0.02, 0.42, high);
	// close by one sees slice upon slice, a fine crease between each two. Farther off it would only be dashes
	float crease = (1.0 - smoothstep(0.02, 0.20, min(f, 1.0 - f) + (g.r - 0.5) * 0.10)) * (1.0 - smoothstep(0.16, 0.42, fwidth(at.x) / thick)) * (1.0 - flat_ * 0.7);
	c *= mix(vec3(1.0), mix(kind < 0.5 ? vec3(0.46, 0.34, 0.30) : vec3(0.60, 0.44, 0.34), vec3(0.78, 0.66, 0.56), cooked), crease);
	c *= mix(mix(mix(vec3(0.62, 0.52, 0.48), vec3(0.58, 0.44, 0.36), cooked), vec3(1.08), gap_), vec3(mix(0.80, 1.06, smoothstep(0.25, 0.75, dome))), flat_ * 0.85);
	ALBEDO = c;
	float shine = max(z.b, max(0.55 * z.g, glaze(brown, 0.0) * 0.8)) * smoothstep(0.35, 0.85, high);
	if (cap > 0.5) shine = mix(0.75, 0.45, cooked) * smoothstep(0.30, 0.75, g.g * 0.5 + g.r * 0.5) * smoothstep(0.001, 0.006, laid.x);      // still wet from the marinade
	SPECULAR = 0.55 * shine;
	ROUGHNESS = mix(0.50, 0.30, shine);

	// every slice is round at its edge and every fibre throws a little shadow
	vec3 axis = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	vec3 n = NORMAL;
	vec3 round_ = normalize(cross(axis, n));
	float slope = (f * 2.0 - 1.0) * abs(f * 2.0 - 1.0) * mix(0.95, 0.18, flat_);
	float e = 1.0 / 256.0;
	float fx = texture(flesh, uv + vec2(e, 0.0)).r - g.r;
	float fy = along(line, round_about * 38.0 + 0.35) - along(line, round_about * 38.0 - 0.35);
	if (cap > 0.5) NORMAL = normalize(n + (VIEW_MATRIX * MODEL_MATRIX * vec4(laid.zw, 0.0, 0.0)).xyz * 0.55 * smoothstep(0.018, 0.002, laid.x));
	else NORMAL = normalize(n + axis * (slope - fx * 0.35) - round_ * fy * mix(0.9, 0.12, flat_));
	IRRADIANCE = vec4(warmth, 1.0);

	// fat that boils on the side towards the fire: small bright dots that come and go, eight pictures a second
	float side = smoothstep(0.05, 0.85, dot(normalize(out_), to_fire));
	vec2 dot_ = floor(vec2(at.x / 0.0042, turn * 200.0));
	float beat = floor(TIME * 8.0);
	float pop = step(0.965, some2(dot_ + floor((beat + some2(dot_) * 40.0) / 4.0) * 7.31)) * side * hot * cooked * step(0.10, z.b) * (1.0 - smoothstep(0.85, 1.05, brown));
	float coal = smoothstep(1.00, 1.18, brown) * side * hot * step(high, 0.35);
	// it glistens: the light of the sky and of the fires in the fat, whichever way you look at it
	float wetly = smoothstep(0.90, 0.995, dot(NORMAL, normalize(vec3(-0.25, 0.62, 0.74)))) * shine * (cap > 0.5 ? 0.45 * smoothstep(0.45, 0.72, g.b) : smoothstep(0.45, 0.8, g.r + 0.25 * g.b));
	vec3 ember = c * vec3(1.0, 0.36, 0.10) * smoothstep(-0.30, 0.95, dot(normalize(out_), to_fire)) * hot * 0.85 * mix(0.45, 1.0, gap_);      // the coals shine round its edge
	EMISSION = ember + c * vec3(1.5, 1.15, 0.8) * wetly * 1.3 + vec3(1.0, 0.60, 0.24) * pop * 0.50 + vec3(0.95, 0.17, 0.02) * coal * (0.5 + 0.5 * sin(TIME * 2.3 + s));
}
