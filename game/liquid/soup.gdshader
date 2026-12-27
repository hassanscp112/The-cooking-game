// The top of a soup. The big shapes (the hollow a stirred pot gets, the wave at the ladle, rings, boiling) lift the net,
// the small ones come out of the moving colour picture. One lantern is mirrored in it wherever you stand: that is what makes it look wet.
shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;    // the lantern's shadow has coarse steps, on a moving top they looked like torn paper

uniform sampler2D dye : filter_linear, repeat_disable;      // rgb: colour, a: grain
uniform float dot_size = 0.0078125;
uniform float moving_colour = 0.0;      // 0: plain (ladle, jug)
uniform vec3 plain = vec3(0.6, 0.33, 0.09);
uniform float deep = 1.0;               // 0 nearly empty: the bottom shines through
uniform float cloud = 0.5;
uniform vec3 pot = vec3(0.42, 0.2, 0.1);  // the vessel's own colour, seen through thin soup
uniform float oily = 0.0;               // 1: nothing but oil. A thin layer of it is golden already
uniform float depth = 0.1;              // metres down to the bottom, for clear water
uniform float bed = 0.0;                // rice lies in it, so many metres under the surface; 0: nothing does
uniform vec3 bed_colour : source_color = vec3(0.8, 0.73, 0.6);
uniform sampler2D grains : filter_nearest, repeat_enable;
uniform float wide = 0.1;               // metres from the middle to the wall
uniform float flare = 0.0;              // how fast the vessel gets wider there
uniform float staves = 0.0;             // a wooden vessel: so many boards round it
uniform vec2 boards = vec2(1.0, 0.0);   // and which way the ones in its bottom lie
uniform vec4 eyes[16];                  // x, y, size, 0: golden eyes of fat
uniform int eye_count = 0;
uniform vec4 laid[32];                  // what swims in it: x, y, how wide, and how high the top stands there
uniform int laid_count = 0;
uniform vec3 fat_is = vec3(1.0);        // the fat on it is golden; with chili or shrimp in it this makes it red
uniform float golden = 0.0;             // there is real oil on it, not only what broth has
uniform float thick = 0.2;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
uniform float shine = 1.0;               // how much of the lantern or the fire is mirrored in it
uniform float warmth = 0.0;              // what the camp fire gives it. No lamp does that, see look/evening.gdshaderinc
#include "res://liquid/wet.gdshaderinc"
#include "res://liquid/high.gdshaderinc"
varying vec2 p;
varying vec3 at;
varying vec3 up;

// sauce and porridge are no mirror: soft lumps lie in them, about a centimetre wide
float lump(vec2 q) {
	vec2 i = floor(q);
	vec2 f = q - i;
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.7, 31.1)), dot(i + vec2(1.0, 0.0), vec2(12.7, 31.1)), dot(i + vec2(0.0, 1.0), vec2(12.7, 31.1)), dot(i + 1.0, vec2(12.7, 31.1)))) * 437.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

float lumps(vec2 q) {
	return lump(q) + 0.55 * lump(mat2(vec2(1.7, 0.9), vec2(-0.9, 1.7)) * q + 3.0);
}

void vertex() {
	p = VERTEX.xz;
	float edge = smoothstep(0.90, 1.0, length(p));
	float h = high(p);
	const float STEP_ = 0.03;
	vec2 g = vec2(high(p + vec2(STEP_, 0.0)) - h, high(p + vec2(0.0, STEP_)) - h) / STEP_;
	g -= p * edge * 0.9 * (1.0 - thick * 0.5);                 // it creeps up the wall a little
	float still = 0.0;                                          // it lies still on what it carries: small waves don't wash over a slice
	vec2 there = vec2(0.0);                                     // between two of them the nearer one says how high
	for (int i = 0; i < laid_count; i++) {
		vec2 d = (p - laid[i].xy) / max(laid[i].z, 0.001);
		float q = dot(d, d);
		float on = 1.0 - smoothstep(1.2, 2.8, q);
		still = max(still, on);
		q = q * q + 0.02;
		there += vec2(laid[i].w, 1.0) * on / (q * q);
	}
	h = mix(h, there.x / max(there.y, 0.0001), still);
	g *= 1.0 - still;
	h = min(h, mix(0.5, lip, smoothstep(0.55, 0.93, length(p))));
	VERTEX.y = h + edge * min(0.018, lip * 0.3);
	VERTEX.xz *= 1.0 + clamp(h, -0.4, 0.4) * flare;             // up the wall there is more room, down there is less
	float over = max(wave(p) - 1.0, 0.0) * step(lip, 0.45);
	VERTEX.xz *= 1.0 + over * 0.34 * edge;                      // over the rim, and hanging down outside
	VERTEX.y += over * mix(0.10, -0.02, smoothstep(0.95, 1.0, length(p)));
	up = vec3(-g.x, 1.0, -g.y);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(vec3(-g.x, 1.0, -g.y));
}

void fragment() {
	vec2 uv = p * 0.5 + 0.5;
	vec4 c = vec4(plain, 0.5);
	vec4 cx = textureLod(dye, uv + vec2(dot_size * 2.5, 0.0), 0.0);
	vec4 cy = textureLod(dye, uv + vec2(0.0, dot_size * 2.5), 0.0);
	vec4 c0 = textureLod(dye, uv, 0.0);
	c = mix(c, c0, moving_colour);
	vec3 col = c.rgb * c.rgb * (0.6 + 0.4 * c.rgb);            // the picture holds screen colours
	// the grain darkens and lightens a little: streaks that show which way it goes
	float grain = (c.a - 0.5) * moving_colour;
	float big = clamp(whirls * 0.5 - 0.5, 0.0, 1.0) * smoothstep(0.15, 0.45, cloud);      // so wide a top would be one flat colour: there the streaks are stronger, and pale froth goes round in them
	col *= 1.0 + grain * mix(0.55, 1.5, big);
	float froth = smoothstep(0.04, 0.20, grain) * big;
	col = mix(col, col * 1.25 + vec3(0.085, 0.060, 0.034), froth * 0.55);
	float r = length(p);
	// thin and clear: the vessel shines through at the rim and when it is nearly empty
	float through = (1.0 - cloud) * max(smoothstep(0.62, 1.05, r) * 0.55, (1.0 - deep) * 0.8);
	col = mix(col, pot * (0.35 + col * 1.6), through);
	col *= mix(0.80, 1.0, smoothstep(0.0, 0.95, r));
	vec3 n = up;
	vec2 g = vec2(cx.a - c0.a, cy.a - c0.a) + (vec2(dot(cx.rgb, vec3(0.333)), dot(cy.rgb, vec3(0.333))) - dot(c0.rgb, vec3(0.333))) * 1.4;
	n.xz -= g * moving_colour * 0.60;
	// fat: flat golden lenses, each with a dark line round it and a bright one inside
	float gold = 0.0;
	float line = 0.0;
	for (int i = 0; i < eye_count; i++) {
		vec2 d = p - eyes[i].xy;
		float s = eyes[i].z;
		float l = length(d) / s;
		float in_it = 1.0 - smoothstep(0.70, 1.0, l);
		gold = max(gold, in_it);
		line = max(line, in_it * smoothstep(0.45, 0.85, l));
		n.xz += d / s * in_it * 0.18;
	}
	float dyed = clamp((fat_is.r - fat_is.g) * 1.6, 0.0, 1.0);
	col = mix(col, mix(col * vec3(1.65, 1.45, 1.0) + vec3(0.060, 0.032, 0.002), vec3(1.00, 0.62, 0.10) * fat_is, dyed), gold * mix(0.45, 0.62, dyed));
	col = mix(col, mix(col, vec3(0.80, 0.54, 0.040), 0.75) * 1.05, gold * golden * 0.9);
	col = mix(col, col * (0.78 - 0.16 * golden + 0.12 * dyed), line);
	float stiff = smoothstep(0.55, 0.72, thick);
	if (stiff > 0.0) {
		vec2 q = p * wide * 105.0 + 40.0;
		float l = lumps(q);
		n.xz -= vec2(lumps(q + vec2(0.25, 0.0)) - l, lumps(q + vec2(0.0, 0.25)) - l) * 2.2 * stiff;
		col *= mix(1.0, 0.62 + 0.50 * l, stiff);
	}
	n = normalize(n);
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float clear = 1.0 - smoothstep(0.12, 0.42, cloud);
	float stain = 0.0;                                          // clear but coloured: young broth, tea
	if (clear > 0.01) {                                         // clear water: you look through it at the wall and the bottom, bent and wobbling
		vec3 t = refract(-v, normalize(n * vec3(1.6, 1.0, 1.6)), 0.75);
		vec2 q = p * wide;
		float a = max(dot(t.xz, t.xz), 1e-5);
		float b = dot(q, t.xz);
		float wall = (-b + sqrt(max(b * b - a * (dot(q, q) - wide * wide), 0.0))) / a;
		float down = bed > 0.0 ? bed : depth;
		float ground = down / max(-t.y, 0.05);
		float way = min(wall, ground);
		vec2 h = q + t.xz * way;
		float mist = 0.02 + 0.45 * smoothstep(0.08, 0.30, cloud);              // where the wall meets the bottom: a line in water, no line in a young broth
		float side = smoothstep(-mist, mist, (ground - wall) / wide);
		float gap = mix(abs(fract(dot(h, boards) / 0.046) - 0.5), abs(fract(atan(h.y * boards.x - h.x * boards.y, dot(h, boards)) / TAU * staves) - 0.5), side);
		vec3 under = pot * mix(1.0, 1.0 - 0.65 * smoothstep(0.40, 0.48, gap), step(0.5, staves));
		float turned = abs(fract(length(h) / 0.017) - 0.5) * 2.0;      // no boards: the rings from turning it
		under *= 1.0 + (1.0 - step(0.5, staves)) * (0.75 - 0.45 * (1.0 - 0.8 * smoothstep(0.03, 0.08, depth)) * smoothstep(0.62, 0.95, turned) * (1.0 - side));
		under *= mix(0.80, 1.05, side) * (1.0 - 0.35 * smoothstep(0.75, 1.0, length(h) / wide) * (1.0 - side));
		if (bed > 0.0 && side < 0.5) {
			under = bed_colour * (0.16 + 0.62 * texture(grains, h / 0.175).r);
		}
		float wink = textureLod(dye, h / wide * 0.5 + 0.5, 0.0).a * moving_colour;       // light that the waves gather on the bottom
		float strong = max(c.r, max(c.g, c.b));
		stain = smoothstep(0.09, 0.24, strong - min(c.r, min(c.g, c.b)));
		under *= 1.0 + mix(1.4, 0.5, stain) * smoothstep(0.54, 0.66, wink);
		vec3 gone = exp(-(way + down * 0.5) * vec3(4.2, 2.6, 3.0) / whirls);      // a big pot would be a black hole
		// a clay pot is red: without some blue-green of its own, and more of it the deeper it is, water in there looks like soup
		vec3 through = mix(under * gone, vec3(dot(under, vec3(0.30, 0.55, 0.15))) * vec3(0.58, 1.04, 1.34) * gone, bed > 0.0 && side < 0.5 ? 0.10 : 0.66);      // on white rice it needs less, or the rice is blue
		through += vec3(0.060, 0.150, 0.235) * (1.0 - gone * 0.55) * (bed > 0.0 && side < 0.5 ? 0.30 : 1.0);
		// that blue-green and a golden broth would make olive: what has a colour of its own is a stained glass instead, darker the deeper it is
		// dark yellow looks green, so a golden one is kept light and a little redder. Tea must not be: it would look like juice
		float yellow = smoothstep(0.30, 0.65, c.g * c.g / max(c.r * c.r, 0.001));
		vec3 glass = clamp(c.rgb * c.rgb / mix(0.80, strong * strong, yellow), vec3(0.05), vec3(1.0));
		vec3 lit = mix(under, vec3(dot(under, vec3(0.45, 0.45, 0.10))) * 1.6, mix(0.75, 0.60, yellow)) * mix(vec3(1.15, 1.20, 1.0), vec3(1.10, 0.98, 0.80), yellow)
			* pow(glass, vec3(clamp(way * 11.0 + oily * 0.55, 0.25, 1.3))) + col * vec3(0.62, 0.58, 0.48) * (1.0 - exp(-way * 9.0));
		lit = mix(lit, vec3(0.60, 0.44, 0.060) * (0.70 + 1.1 * dot(under, vec3(0.3, 0.6, 0.1))), oily * mix(0.40, 0.80, 1.0 - exp(-way * 26.0)));      // yellow, never amber
		col = mix(col, mix(through, lit, stain), clear);
	}
	vec4 m = mirror(n, v, 1.0 - 0.6 * stiff);
	m.x = mix(m.x, smoothstep(0.86, 1.0, m.y), 0.85 * (1.0 - clear));      // in what is not clear its light is soft: with a hard edge it looked like a torn piece of paper
	float sky = 0.0;
	if (clear > 0.01) {                                         // and the lantern lies in it, broken up by every little wave, with a thin line of light where it creeps up the wall
		vec2 away = normalize(at.xz - CAMERA_POSITION_WORLD.xz + vec2(1e-4));
		vec2 side = vec2(-away.y, away.x);
		vec2 wave = n.xz + 0.020 * vec2(sin(p.y * 13.0 + TIME * 2.3) + sin(p.x * 7.0 - p.y * 9.0 - TIME * 1.7), sin(p.x * 11.0 - TIME * 2.0) + sin(p.x * 6.0 + p.y * 10.0 + TIME * 2.9));
		float size = clamp(0.020 / wide, 0.07, 0.22);
		vec2 d = p - away * 0.30 + side * 0.26 - wave * 1.3;
		d = vec2(dot(d, side) * 0.62, dot(d, away));
		float lit = 1.0 - smoothstep(size * 0.55, size, length(d));
		d = p - away * 0.44 - side * 0.34 - wave * 1.7;
		lit += 0.55 * (1.0 - smoothstep(size * 0.25, size * 0.5, length(d)));
		lit += 0.40 * smoothstep(0.88, 0.94, r) * (1.0 - smoothstep(0.96, 1.0, r)) * smoothstep(0.25, 0.95, dot(p / max(r, 0.01), normalize(side * -0.6 + away)));
		m.x = mix(m.x, lit, clear);
		// the evening sky lies on the far half of it, with a wobbling edge
		sky = clear * (1.0 - 0.75 * stain) * (1.0 - oily) * (0.25 + 0.75 * smoothstep(-0.05, 0.05, dot(p, normalize(away - side * 0.5)) - 0.30 + wave.x * 3.0 + wave.y * 2.0));
	}
	float dim = 1.0;                                            // and it is darker right beside it: without that it seems to lie on top
	for (int i = 0; i < laid_count; i++) {
		vec2 d = (p - laid[i].xy) / max(laid[i].z * 1.6, 0.001);
		float in_ = clamp(1.0 - length(d), 0.0, 1.0);
		dim *= 1.0 - 0.62 * in_ * in_ * (3.0 - 2.0 * in_);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(vec3(0.42, 0.30, 0.20), vec3(1.0), dim) * clamp(col * mix(vec3(0.90, 0.86, 0.84), vec3(1.0), clear), 0.0, 1.0);   // room for the light on it: too bright, and red turns yellow, yellow green
	float sheen = m.y * m.y;                                    // one broad soft light that lies over the whole top, and a little hard one in its middle
	// a bowl is so small and still that this light fills all of it, and a golden broth would be as pale as milk: there it is as golden as the broth
	vec3 soft_light = mix(vec3(1.0), col * 0.85, (1.0 - clear) * (1.0 - smoothstep(0.065, 0.12, wide)));
	EMISSION = (0.25 + 0.75 * dim) * (mix(vec3(1.0, 0.68, 0.44), lamp, clear) * shine * (m.x * (mix(0.08, 0.60, clear) + 0.34 * m.z) + soft_light * (sheen * mix(0.16, 0.03, clear) * (0.30 + 1.3 * m.z) + m.z * 0.10)) + sky * vec3(0.034, 0.082, 0.096) + col * vec3(1.0, 0.92, 0.80) * (0.05 + 0.04 * (1.0 - shine) + warmth));
}

void light() {
	float d = dot(NORMAL, LIGHT);
	// light goes into soup and comes out again: no hard dark side
	// by lamplight alone every brown broth was as red as wine: what is in it keeps some of its own colour. A yellow one needs the lamp, or it is olive
	float own = 0.42 * smoothstep(0.12, 0.30, cloud) * (1.0 - 0.6 * smoothstep(0.62, 0.74, ALBEDO.g / max(ALBEDO.r, 0.01)));
	vec3 lamp_is = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.42, 0.50, 0.08))), own);
	DIFFUSE_LIGHT += lamp_is * ATTENUATION * clamp(d * 0.75 + 0.25, 0.0, 1.0) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float moon = LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0;             // as wide as the lantern's its blue light would make a bowl of soup grey
	// narrow and warm on what is not clear, and in a bowl: a wide white one lay on soup like milk, and white over brown is mauve, broth looked like wine
	float milky = smoothstep(0.12, 0.42, cloud);
	float small = 1.0 - smoothstep(0.065, 0.12, wide);
	float tight = mix(120.0, 260.0, max(milky, small));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(max(dot(NORMAL, h), 0.0), mix(tight, 500.0, moon)) * mix(vec3(0.13, 0.12, 0.15), vec3(0.15, 0.115, 0.065) * mix(vec3(1.0), ALBEDO * 0.7, small), milky);
}
