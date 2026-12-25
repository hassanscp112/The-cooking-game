// The big carp, from the moment the knife goes in until it is eaten. How it folds open: fold.gdshaderinc. How it cooks: two small
// pictures that open_carp.gd paints, 24 places along the fish and 16 across, the inside above and the skin below.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://seafood/fold.gdshaderinc"
#include "res://cooking/browning.gdshaderinc"

uniform sampler2D skin : source_color, filter_nearest, repeat_disable;
uniform sampler2D inner : source_color, filter_nearest, repeat_disable;
uniform sampler2D pulp : filter_linear, repeat_enable;                  // what a thick sauce is made of
uniform sampler2D map : filter_nearest, repeat_disable;             // r: seams between the flakes, g: ribs and edges, b: grain
uniform sampler2D spice : filter_linear, repeat_disable;            // r: turmeric, g: tamarind, b: coarse salt, a: herbs
uniform float slit = 0.0;
uniform float flat_ = 0.0;
uniform float curl = 0.0;
uniform float runs = 0.0;                                           // how much fat runs down it
uniform vec2 down = vec2(0.0, 1.0);                                 // which way that is, on the pictures
uniform vec3 warmth = vec3(0.36, 0.225, 0.115);

// for the knife, as in cutting/food.gdshader: a piece's own zero point, a cut that is being made, and where the next one will go
uniform vec3 middle = vec3(0.0);
uniform vec4 blade = vec4(0.0);
uniform vec4 edge = vec4(0.0);
uniform float gape = 0.0;
uniform float gape_most = 0.004;
uniform vec4 mark = vec4(0.0);

varying vec3 place;
varying vec2 spot;                                                   // where it is on the pictures
varying float lies;                                                  // 1 as soon as it lies open

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	place = p + middle;
	vec2 on;
	if (COLOR.r > 0.99) {                                             // Carp_Open or a piece of it: it lies open already
		lies = 1.0;
		p = place;
		vec3 m = middle;
		vec3 none = n;
		puffed(p, UV, 1.0, on);
		curled(p, n, curl);
		curled(m, none, curl);
		p -= m;
		if (gape != 0.0) {
			p += blade.xyz * min(max(dot(place, edge.xyz) - edge.w, 0.0) * gape, gape_most);
		}
	} else {
		lies = smoothstep(0.9, 1.25, slit);
		unfold(p, n, COLOR, slit, flat_, curl);
		puffed(p, UV, lies, on);
		curled(p, n, curl * lies);
		place = p;
	}
	spot = on;
	VERTEX = p;
	NORMAL = n;
}

float chance(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// from raw and glassy over gold and brown to coal. Like cooking/browning.gdshaderinc, with more yellow in its gold, for light by a fire is red enough
vec3 grilled(vec3 c, float b) {
	c = mix(c, c * vec3(1.02, 0.86, 0.44), smoothstep(0.08, 0.36, b));
	c = mix(c, vec3(0.330, 0.158, 0.040) * (0.55 + 0.8 * c.g), smoothstep(0.38, 0.62, b));
	c = mix(c, vec3(0.062, 0.021, 0.008), smoothstep(0.62, 0.86, b));
	return mix(c, vec3(0.012, 0.0085, 0.0070), smoothstep(0.84, 1.04, b));
}

void fragment() {
	vec3 c;
	vec2 at = spot;
	bool in_side = UV.x > 1.0;
	bool cut = UV.x < 0.0;
	bool fin = !in_side && !cut && UV.x > 0.5 && UV.y > 0.5;
	float raw_shine = 0.0;
	if (in_side) {
		at = UV - vec2(1.0, 0.0);
		c = texture(inner, at).rgb;
		raw_shine = 0.55;
		c = mix(vec3(dot(c, vec3(0.30, 0.55, 0.15))), c, 0.62) * vec3(0.82, 0.90, 0.98);
	} else if (cut) {
		c = texture(inner, vec2(fract(place.x * 4.0 + place.z * 4.0), 0.86 + 0.09 * fract(place.y * 24.0))).rgb * 0.92;
		raw_shine = 0.4;
	} else {
		c = texture(skin, UV).rgb;
		raw_shine = 0.35;
	}
	vec2 dot_ = (floor(at * 256.0) + 0.5) / 256.0;
	vec3 m = texture(map, in_side || cut ? dot_ : vec2(fract(at.x * 1.7), 0.80 + 0.16 * fract(at.y * 3.0))).rgb;
	vec2 cell = vec2(clamp(dot_.x, 0.021, 0.979), clamp(dot_.y, 0.032, 0.968) * 0.5 + (in_side || cut ? 0.0 : 0.5));
	vec4 f = texture(fire, cell);
	vec4 s = texture(spice, cell) * (in_side || cut ? 1.0 : 0.0);
	vec3 h = texture(high, at).rgb;
	float now = f.r * 1.25;
	float wet = f.g;
	float done = f.b * 2.0;
	float bare = 0.0;                                                   // eaten: only bones and skin are left there
	float light = dot(c, vec3(0.30, 0.55, 0.15));
	float white = 0.0;
	float cooked = smoothstep(0.25, 1.0, done);
	float hollow = 1.0 - smoothstep(0.04, 0.42, h.r + 0.25 * h.g);
	if (in_side || cut) {
		bare = smoothstep(0.40, 0.60, f.a + (h.g - 0.4) * 0.5) * (in_side ? 1.0 : 0.0);
		// glassy and rosy first, then milky from the edges, with the seams between its flakes opening
		white = smoothstep(0.30, 0.72, done + (m.b - 0.5) * 0.34 + m.r * 0.10);
		vec3 milky = vec3(0.86, 0.74, 0.50) * clamp(0.42 + light * 1.35, 0.55, 1.12);
		milky = mix(milky, vec3(0.62, 0.55, 0.45) * (0.75 + 0.35 * m.b), smoothstep(1.30, 1.75, done));
		// the raw hollow has its silvery lining, with the ribs showing through, and a dark red line runs along the meat
		c = mix(c, vec3(0.34, 0.47, 0.56) * (0.35 + 0.9 * light) + vec3(0.16, 0.15, 0.13) * m.g, 0.72 * hollow);
		c = mix(c, vec3(0.30, 0.055, 0.045), 0.55 * m.r * (1.0 - hollow));
		c = mix(c * mix(vec3(1.0), vec3(0.92, 0.80, 0.74), smoothstep(0.0, 0.3, done)), milky, white);
		c = mix(c, c * vec3(0.45, 0.25, 0.12), m.r * smoothstep(0.62, 1.15, done) * 0.75);
		c = mix(c, c * vec3(0.86, 0.80, 0.66), hollow * (1.0 - m.g) * cooked * m.b);
	} else {
		c = mix(c, mix(c, vec3(light), 0.45) * vec3(0.92, 0.78, 0.58), smoothstep(0.1, 0.8, done) * 0.9);
	}
	float hair = floor(dot_.y * 85.0);                                  // the hairs of the brush, each with more or less on it
	float run = dot_.x * 7.0 + chance(vec2(hair, 1.0)) * 9.0;
	float streak = mix(chance(vec2(hair, floor(run))), chance(vec2(hair, floor(run) + 1.0)), smoothstep(0.0, 1.0, fract(run)));
	c = mix(c, c * vec3(0.98, 0.86, 0.30) + vec3(0.02, 0.014, 0.0), s.r * (0.45 + 0.4 * m.b));
	float sauce = clamp(s.g * (0.40 + 0.45 * streak + 0.35 * hollow), 0.0, 1.0);        // it runs into the hollows
	c = mix(c, c * vec3(0.46, 0.24, 0.095) + vec3(0.010, 0.003, 0.0), sauce * 0.80);
	// it browns on its ridges and blisters first, and the hollows stay pale
	float uneven = (h.b - 0.36) * 1.15 * smoothstep(0.02, 0.32, now) * (1.0 - smoothstep(0.86, 1.15, now));
	float b = now + (in_side ? uneven : cut ? 0.0 : uneven * 0.7) + (m.b - 0.5) * 0.22 * smoothstep(0.02, 0.35, now);
	c = grilled(c, b);
	float coal = smoothstep(0.96, 1.16, b);                           // burnt: cracked coal, with a glow deep in the cracks as long as it is hot
	float crack = max(m.r, smoothstep(0.62, 0.35, m.b));
	float ashen = smoothstep(0.62, 0.86, m.b) * smoothstep(1.02, 1.22, now);   // where its grain stands up it is grey with ash
	c = mix(c, mix(vec3(0.105, 0.092, 0.086) * (0.25 + 1.6 * m.b), vec3(0.30, 0.27, 0.25), ashen * 0.55) * (1.0 - 0.75 * crack), coal * smoothstep(0.85, 1.1, now));
	vec3 glow = vec3(0.85, 0.16, 0.02) * smoothstep(0.92, 1.12, now) * m.r * clamp(runs * 1.6, 0.0, 1.0) * (0.45 + 0.35 * sin(TIME * 2.1 + dot_.x * 21.0 + dot_.y * 13.0));
	// the sauce on it: a thin coat lets the brown ridges show, a thick one hides them, and it dries and burns by itself
	float over = 0.0;
	float dry = 0.0;
	vec2 metres = vec2(at.x * BODY, (at.y - 0.5) * 2.0 * high_at(at.x));
	if (coated > 0.5 && in_side) {
		vec4 k = texture(coat, on_coat(dot_));
		vec4 d = texture(coat, on_coat(dot_) + vec2(0.0, 0.5));
		vec4 p = texture(pulp, (floor(metres * 720.0) + 0.5) / 720.0 * 10.5);
		float mm = k.a * 8.0;
		dry = d.r * 2.0;
		over = smoothstep(0.10, 0.60, mm - (h.g - 0.25) * 1.3 * (1.0 - smoothstep(0.9, 2.6, mm)) + (p.r - 0.5) * 0.7) * smoothstep(0.02, 0.12, mm) * (1.0 - bare);
		vec3 own = pow(k.rgb, vec3(2.2));
		vec3 thick = own * mix(0.84 + 0.36 * p.r, 0.62 + 1.05 * p.r, d.g);
		thick *= mix(mix(vec3(1.12, 0.92, 1.0), vec3(1.0, 1.25, 1.3), d.g), vec3(1.05, 0.72, 0.60), d.g * smoothstep(0.52, 0.80, p.a) * (1.0 - p.g));    // the flesh of the tomato is redder than what it swims in
		thick = mix(thick, vec3(0.78, 0.60, 0.30) * (0.55 + 0.6 * p.r) * mix(vec3(1.0), own * 1.6 + 0.35, 0.25), p.g * d.g * 0.92);
		thick = mix(thick, vec3(0.10, 0.21, 0.03), p.b * d.g);
		vec3 on_top = mix(c * (0.30 + 1.9 * own), thick, smoothstep(0.15, 0.85, mm));
		on_top = mix(on_top, on_top * vec3(0.66, 0.42, 0.30), smoothstep(0.15, 1.0, dry));
		on_top = mix(on_top, vec3(0.020, 0.012, 0.008), smoothstep(1.15, 1.75, dry + (p.a - 0.5) * 0.7));
		c = mix(c, on_top, over);
	}
	vec2 grid = floor(dot_ * 128.0);
	float speck = chance(grid);
	if (in_side) {
		float ash = smoothstep(0.75, 1.0, b);
		c = mix(c, vec3(0.72, 0.68, 0.60) * (1.0 - 0.8 * ash), step(1.0 - 0.065 * s.b, speck) * (0.85 - 0.45 * wet));                    // grains of salt
		c = mix(c, vec3(0.045, 0.060, 0.012) * (1.0 - 0.6 * ash), step(1.0 - 0.10 * s.a, chance(grid + 7.0)) * 0.9);     // and bits of herbs
		vec3 left = mix(vec3(0.30, 0.215, 0.120) * (0.55 + 0.7 * m.b), vec3(0.74, 0.66, 0.50), smoothstep(0.3, 0.7, m.g));
		c = mix(c, left, bare);
	}
	if (in_side && f.a > 0.02) {                                         // where a bite came off one sees the white meat between its flakes
		float torn = smoothstep(0.10, 0.30, f.a + (h.g - 0.4) * 0.25) * (1.0 - bare);
		vec3 meat = mix(vec3(0.62, 0.46, 0.30), vec3(0.88, 0.76, 0.56), m.b) * (1.0 - 0.45 * m.r);
		c = mix(c, meat, torn * 0.9);
		over *= 1.0 - torn;
	}
	float shine = max(glaze(b, max(wet, sauce * 0.6 * (1.0 - smoothstep(0.7, 1.0, b)))), raw_shine * (1.0 - white));
	// fat: beads that gather, let go and run down
	if (runs > 0.01 && now < 1.0) {
		vec2 way = normalize(down);
		vec2 q = vec2(dot(dot_ * vec2(1.0, 0.98), vec2(-way.y, way.x)), dot(dot_, way));
		float row = floor(q.x * 42.0);
		float r = chance(vec2(row, 3.0));
		float k = fract(q.y * 1.3 - TIME * (0.05 + 0.09 * r) + r * 7.0);
		float inside_row = 1.0 - smoothstep(0.20, 0.45, abs(fract(q.x * 42.0) - 0.5));
		float bead = smoothstep(0.90, 0.97, k) * step(k, 0.985) * inside_row * step(r, runs * 0.8);
		float tail = smoothstep(0.35, 0.95, k) * inside_row * step(r, runs * 0.8);
		c = mix(c, c * 0.80 + vec3(0.05, 0.022, 0.004), tail * 0.45);
		c += vec3(0.55, 0.34, 0.13) * bead * 0.8;
		shine = max(shine, tail * 0.9);
	}
	shine = max(shine, over * (0.95 - 0.7 * smoothstep(0.1, 1.0, dry)));
	shine *= (1.0 - smoothstep(0.80, 1.02, b) * (1.0 - over)) * (0.35 + 1.0 * m.b) * (1.0 - bare);
	if (dot(mark.xyz, mark.xyz) > 0.1) {
		float off = dot(place, mark.xyz) - mark.w;
		c = mix(c, vec3(1.0, 0.90, 0.68), (1.0 - smoothstep(0.75, 1.35, abs(off) / max(fwidth(off), 0.0002))) * 0.8);
	}
	// its bumps catch the light, and it stays dark between them
	float shade = 1.0;
	if (!fin && !cut) {
		vec2 e = vec2(1.0 / 200.0, 0.0);
		vec2 g;
		if (in_side) {
			g = vec2(stands(at + e.xy) - stands(at - e.xy), stands(at + e.yx) - stands(at - e.yx));
		} else {
			g = -vec2(texture(high, at + e.xy).g - texture(high, at - e.xy).g, texture(high, at + e.yx).g - texture(high, at - e.yx).g) * 0.006 * cooked;
		}
		g /= 2.0 * e.x * vec2(BODY, 2.0 * high_at(at.x));
		if (over > 0.01) {                                               // lumps of tomato and onion in it
			vec2 u = metres * 10.5;
			g += vec2(texture(pulp, u + vec2(0.012, 0.0)).a - texture(pulp, u - vec2(0.012, 0.0)).a, texture(pulp, u + vec2(0.0, 0.012)).a - texture(pulp, u - vec2(0.0, 0.012)).a)
				/ (0.024 / 10.5) * 0.0022 * over * texture(coat, on_coat(at) + vec2(0.0, 0.5)).g;
		}
		vec3 along_ = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
		vec3 across = (VIEW_MATRIX * MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
		vec3 flat_way = normalize(NORMAL);
		NORMAL = normalize(NORMAL - (along_ * g.x + across * g.y) * 1.25 * lies);
		if (in_side) {
			shade = mix(1.0, mix(0.42, 1.0, smoothstep(0.0, 0.34, h.r * 0.8 + h.g * 0.42)), lies * (0.35 + 0.65 * cooked) * (1.0 - bare));
			shade *= mix(COLOR.a, 1.0, 0.4 * flat_);
		}
		// a fire right in front of it makes everything flat: so what looks up is a little brighter, and what looks down darker
		vec3 above = (VIEW_MATRIX * vec4(normalize(vec3(0.25, 1.0, 0.1)), 0.0)).xyz;
		shade *= mix(1.0, 1.0 + 0.62 * (dot(NORMAL, above) - dot(flat_way, above)), lies * (0.4 + 0.6 * cooked));
	}
	shade = clamp(shade, 0.12, 1.6);
	ALBEDO = c * shade * (1.0 - 0.14 * wet);
	SPECULAR = 0.55 * shine;
	ROUGHNESS = 0.34;
	IRRADIANCE = vec4(warmth * (0.35 + 0.65 * min(shade, 1.0)), 1.0);
	EMISSION = glow;
}
