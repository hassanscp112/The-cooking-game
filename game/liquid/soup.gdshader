// The top of a soup. The big shapes (the hollow a stirred pot gets, the wave at the ladle, rings, boiling) lift the net,
// the small ones come out of the moving colour picture. One lantern is mirrored in it wherever you stand: that is what makes it look wet.
shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled, depth_draw_always, blend_premul_alpha;    // the lantern's shadow has coarse steps, on a moving top they looked like torn paper

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;      // taken before this is drawn, as for the ink: what lies under the top
uniform sampler2D dye : filter_linear, repeat_disable;      // rgb: colour, a: grain
uniform float dot_size = 0.0078125;
uniform float moving_colour = 0.0;      // 0: plain (ladle, jug)
uniform vec3 plain = vec3(0.6, 0.33, 0.09);
uniform vec3 pure = vec3(0.6, 0.68, 0.66);      // what colours it, without the water
uniform float cloud = 0.5;
uniform float oily = 0.0;               // 1: nothing but oil. A thin layer of it is golden already
uniform float wide = 0.1;               // metres from the middle to the wall
uniform float flare = 0.0;              // how fast the vessel gets wider there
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

float view_depth(float d, mat4 k) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	return -(k[2][2] * d + k[3][2]) / (k[2][3] * d + k[3][3]);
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
	const vec3 WATER = vec3(-0.478, -0.357, -0.386);            // the water's own colour in Brew.KINDS, as a logarithm: colours mix like paint
	vec3 to_pure = log(max(pure, vec3(0.0)) + 0.02) - WATER;
	float stain = clamp(dot(log(max(c.rgb, vec3(0.0)) + 0.02) - WATER, to_pure) / max(dot(to_pure, to_pure), 0.01), 0.0, 1.0);      // so much of the colour here isn't water's
	float red = smoothstep(0.45, 0.65, 1.0 - max(pure.g, pure.b) / max(pure.r, 0.05));
	vec3 is = clamp(c.rgb * exp(to_pure * (1.0 - stain) * red * 0.85 * smoothstep(0.03, 0.25, stain)), 0.0, 1.0);      // a thinned red stays red: with the water's own colour in it beetroot was pink
	vec3 col = is * is * (0.6 + 0.4 * is) * mix(1.0, 0.74, red);      // the picture holds screen colours
	// the grain darkens and lightens a little: streaks that show which way it goes
	float grain = (c.a - 0.5) * moving_colour;
	float big = clamp(whirls * 0.5 - 0.5, 0.0, 1.0) * smoothstep(0.15, 0.45, cloud);      // so wide a top would be one flat colour: there the streaks are stronger, and pale froth goes round in them
	col *= 1.0 + grain * mix(0.55, 1.5, big);
	float froth = smoothstep(0.04, 0.20, grain) * big;
	col = mix(col, col * 1.25 + vec3(0.085, 0.060, 0.034), froth * 0.55);
	float r = length(p);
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
	float wink = 0.0;
	float glint = 0.0;
	float clear = 1.0 - smoothstep(0.12, 0.42, cloud);
	// How much of it lies between the eye and what is in there: the pot's wall, a carrot, the ladle. All of that is really there and
	// drawn already; the more soup before it, the less of it is left
	float own = max(-VERTEX.z, 0.01);
	float way = max(0.0, (view_depth(textureLod(scene_depth, SCREEN_UV, 0.0).r, INV_PROJECTION_MATRIX) - own) * length(VERTEX) / own);
	float yellow = smoothstep(0.30, 0.65, pure.g * pure.g / max(pure.r * pure.r, 0.001));
	float murk = mix(6.5 + 10.0 * min(stain / (1.02 - stain), mix(12.0, 3.0, max(oily, yellow))), 45.0, smoothstep(0.10, 0.40, cloud));      // a golden broth is clear: one sees what lies in it
	murk = mix(murk, 340.0, smoothstep(0.40, 0.90, cloud));
	float left = exp(-way * murk);
	if (clear > 0.01) {
		vec3 deep_ = vec3(0.110, 0.215, 0.270) / whirls;          // water has a little colour of its own, more of it the deeper it is
		// dark yellow looks green, so a golden one is kept light and a little redder. Tea must not be: it would look like juice
		vec3 lit = pure * pure * mix(0.6 + 0.4 * pure, vec3(0.45, 0.37, 0.34) / max(pure.r, 0.05), 0.85 * yellow);
		lit *= mix(1.0, 0.40, red);                                // through a thin red one the light comes back from the copper: as bright as paint it seemed to glow
		lit.g = max(lit.g, lit.r * 0.15 * red * smoothstep(0.0, 0.05, pure.g - pure.b));
		lit = mix(lit, vec3(0.62, 0.45, 0.055), oily);            // yellow, never amber
		col = mix(col, mix(deep_, lit, smoothstep(0.0, 0.16, max(stain, oily))), clear);
		// light that the waves gather dances over all that lies in there
		vec2 there = (p - v.xz * way / wide) * 0.5 + 0.5;
		wink = clear * left * moving_colour * smoothstep(0.52, 0.66, textureLod(dye, there, 0.0).a) * smoothstep(0.0, 0.02, way);
	}
	float olive = smoothstep(0.50, 0.75, col.g / max(col.r, 0.001)) * (1.0 - smoothstep(0.96, 1.06, col.g / max(col.r, 0.001))) * (1.0 - clear);      // dark yellow looks green. Only what is green is that
	col.g = mix(col.g, min(col.g, col.r * 0.58 + col.b * 0.38), olive);
	col = mix(col, col.g * vec3(0.38, 0.70, 0.10), 0.85 * smoothstep(1.3, 2.6, col.g / max(col.r, 0.001)));      // the green of leaves that were cooked, not of a potion
	vec4 m = mirror(n, v, 1.0 - 0.6 * stiff);
	m.x = mix(m.x, smoothstep(0.86, 1.0, m.y), 0.85 * (1.0 - clear));      // in what is not clear its light is soft: with a hard edge it looked like a torn piece of paper
	float sky = 0.0;
	if (clear < 0.99) {                                         // a small warm light lies in every bowl, and the far side of it is a little brighter: without them a still soup was nothing but paint
		vec2 away = normalize(at.xz - CAMERA_POSITION_WORLD.xz + vec2(1e-4));
		vec2 side = vec2(-away.y, away.x);
		float small = 1.0 - smoothstep(0.065, 0.14, wide);
		vec2 d = p - away * 0.46 + side * 0.34 - n.xz * 1.1;
		d = vec2(dot(d, side) * 0.55, dot(d, away) * 1.15);
		float spot_ = 1.0 - smoothstep(0.05, 0.13, length(d));
		d = p - away * 0.60 - side * 0.12 - n.xz * 1.3;
		spot_ += 0.5 * (1.0 - smoothstep(0.02, 0.07, length(vec2(dot(d, side) * 0.7, dot(d, away)))));
		col.g = max(col.g, (col.r - col.b) * 0.17 * smoothstep(0.0, 0.05, pure.g - pure.b) * (1.0 - clear));      // light that went through a red soup comes out warm: without any green it was plastic
		glint = spot_ * (1.0 - clear) * (1.0 - stiff) * mix(0.35, 1.0, small);
		col *= mix(1.0, 0.80 + 0.36 * smoothstep(-0.9, 0.9, dot(p, away)), 1.0 - clear);
	}
	if (clear > 0.01) {                                         // and the lantern lies in it, broken up by every little wave, with a thin line of light where it creeps up the wall
		vec2 away = normalize(at.xz - CAMERA_POSITION_WORLD.xz + vec2(1e-4));
		vec2 side = vec2(-away.y, away.x);
		vec2 wave = n.xz + 0.014 * vec2(sin(p.y * 13.0 + TIME * 2.3) + sin(p.x * 7.0 - p.y * 9.0 - TIME * 1.7), sin(p.x * 11.0 - TIME * 2.0) + sin(p.x * 6.0 + p.y * 10.0 + TIME * 2.9));
		float size = clamp(0.020 / wide, 0.07, 0.22);
		vec2 d = p - away * 0.30 + side * 0.26 - wave * 1.3;
		d = vec2(dot(d, side) * 0.62, dot(d, away));
		float lit = 0.75 * (1.0 - smoothstep(size * 0.15, size, length(d)));
		d = p - away * 0.44 - side * 0.34 - wave * 1.7;
		lit += 0.40 * (1.0 - smoothstep(size * 0.10, size * 0.5, length(d)));
		lit += 0.25 * smoothstep(0.88, 0.94, r) * (1.0 - smoothstep(0.96, 1.0, r)) * smoothstep(0.25, 0.95, dot(p / max(r, 0.01), normalize(side * -0.6 + away)));
		m.x = mix(m.x, lit, clear);
		// the evening sky lies on the far half of it, with a wobbling edge
		sky = clear * (1.0 - 0.75 * stain) * (1.0 - oily) * (0.25 + 0.75 * smoothstep(-0.30, 0.30, dot(p, normalize(away - side * 0.5)) - 0.30 + wave.x * 3.0 + wave.y * 2.0));
	}
	float dim = 1.0;                                            // and it is darker right beside it: without that it seems to lie on top
	for (int i = 0; i < laid_count; i++) {
		vec2 d = (p - laid[i].xy) / max(laid[i].z * 1.6, 0.001);
		float in_ = clamp(1.0 - length(d), 0.0, 1.0);
		dim *= 1.0 - 0.62 * in_ * in_ * (3.0 - 2.0 * in_);
	}
	dim = mix(dim, 1.0, clear);
	float full = 1.0 - left;
	float edge_ = smoothstep(0.0, 0.0012, way) * (1.0 - smoothstep(0.0012, 0.0045, way));      // it creeps up on what looks out of it: a thin line of light there
	edge_ *= 1.0 - smoothstep(1.5, 4.0, way / max(fwidth(way), 1e-5));      // only a line: what is thin all over, as in a bowl that is nearly empty, was as white as milk
	ALPHA = clamp(full, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = full * mix(vec3(0.42, 0.30, 0.20), vec3(1.0), dim) * clamp(col * mix(vec3(0.90, 0.86, 0.84), vec3(1.0), clear), 0.0, 1.0);   // room for the light on it: too bright, and red turns yellow, yellow green
	float sheen = m.y * m.y;                                    // one broad soft light that lies over the whole top, and a little hard one in its middle
	// a bowl is so small and still that this light fills all of it, and a golden broth would be as pale as milk: there it is as golden as the broth
	vec3 soft_light = mix(vec3(1.0), col * 0.85, (1.0 - clear) * (1.0 - smoothstep(0.065, 0.12, wide)));
	EMISSION = (0.25 + 0.75 * dim) * (mix(vec3(1.0, 0.68, 0.44), lamp, clear) * shine * (m.x * (mix(0.08, 0.60, clear) + 0.34 * m.z) + soft_light * (sheen * mix(0.16, 0.03, clear) * (0.30 + 1.3 * m.z) + m.z * 0.10)) + sky * vec3(0.034, 0.082, 0.096) + lamp * (wink * 0.055 + edge_ * 0.08) + vec3(1.0, 0.80, 0.52) * glint * (0.10 + 0.20 * shine) + full * col * vec3(1.0, 0.92, 0.80) * (0.05 + 0.04 * (1.0 - shine) + warmth));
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
