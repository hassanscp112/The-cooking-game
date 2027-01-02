// The dough of a pizza with its sauce and its molten cheese. It has two shapes, raw and risen, and goes from one to the other place by place.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled;

#include "pizza.gdshaderinc"
#include "res://dough/dough.gdshaderinc"
uniform sampler2D hue : source_color, filter_linear, repeat_disable;  // the sauce
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;     // raw dough, as in dough/dough.gdshader
uniform float kneaded = 1.0;
uniform float flour = 0.35;
uniform float sag = 0.0;                                              // held by its edge it hangs down
uniform vec3 held_at = vec3(0.0);
uniform float round_ = 0.15;                                          // how wide the pizza is, metres from its middle
varying vec2 wrap;                                                    // where a dot lies on the skin, also down its side
varying vec3 up;                                                      // its normal, in its own space
varying vec3 at;
varying vec3 at_own;
varying float part;                                                   // 1 skin, 0.7 its underside, 0.4 the inside that a knife has opened

// Bubbles in bread: 1 in one, 0 between them. Two or three sizes in every square of p
float bubbles(vec2 p) {
	vec2 c = floor(p);
	float most = 0.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 k = c + vec2(float(i), float(j));
			vec3 r = fract(sin(vec3(dot(k, vec2(127.1, 311.7)), dot(k, vec2(269.5, 183.3)), dot(k, vec2(419.2, 371.9)))) * 43758.5453);
			vec2 d = p - k - r.xy;
			float far = length(d) / (0.12 + 0.46 * r.z * r.z);
			most = max(most, 1.0 - smoothstep(0.80, 1.0, far));
		}
	}
	return most;
}

// cream stays white and oil golden: only tomatoes have red pulp in them, and get darker in the oven
float tomato(vec3 own) {
	return smoothstep(0.30, 0.75, (own.r - own.g) / max(own.r, 0.01));
}

// The inside of a baked crust, seen where it was cut: bread with bubbles in it, sauce, cheese, and a brown line all around
vec3 crumb(vec2 uv, vec2 place, float top, float bottom, float brown, float melt, vec4 c) {
	float y = place.y * 1000.0;                                          // millimetres over the table
	float tall = top * 60.0;
	float low = bottom * 60.0;
	float fine = texture(spots, place * vec2(9.0, 13.0)).b;
	float run = texture(spots, vec2(place.x * 9.0, 0.31)).b;            // the knife drags a little of it down
	float cheese = cheese_on(uv, c, melt) * (0.8 + 1.0 * run);
	float sauce = c.r * MOST * (1.0 - 0.45 * melt) * (0.9 + 0.5 * run);
	float under = tall - y;                                              // so far below the skin
	float big = smoothstep(7.0, 14.0, tall - low - cheese - sauce);      // the rim is full of large holes
	float hole = max(bubbles(place * vec2(230.0, 420.0)) * 0.75 * (1.0 - big), bubbles(place * vec2(120.0, 165.0)) * big);
	vec3 bread = mix(vec3(0.84, 0.69, 0.44), vec3(0.90, 0.78, 0.55), big) * (0.88 + 0.22 * fine);
	bread = mix(bread, mix(vec3(0.62, 0.44, 0.23), vec3(0.56, 0.38, 0.20), big), hole);
	float edge = min(y - low, under + (cheese + sauce > 0.6 ? 90.0 : 0.0));                     // to the crust below or above
	float shell = 1.0 - smoothstep(0.7, 1.3 + 1.0 * fine, edge);
	bread = mix(bread, browned(vec3(0.68, 0.43, 0.19), brown * 0.8, fine), shell);
	vec3 own = texture(hue, uv).rgb;
	vec3 red = own * mix(vec3(0.80 + 0.2 * fine), (0.55 + 0.5 * fine) * vec3(0.85, 0.70, 0.60), tomato(own));
	vec3 col = mix(bread, red, step(under, cheese + sauce) * step(0.35, sauce));
	vec3 milk = mix(vec3(0.90, 0.72, 0.40), vec3(0.95, 0.87, 0.70), smoothstep(0.1, 0.8, c.a)) * (0.88 + 0.2 * fine);
	return mix(col, milk, step(under, cheese) * step(0.25, cheese));
}

void vertex() {
	part = COLOR.a;
	if (frozen) {
		up = NORMAL;
	} else {
		vec4 s = baked_at(UV2);
		float rise = smoothstep(0.0, 1.0, s.b);
		VERTEX = mix(VERTEX, CUSTOM0.xyz, rise);
		up = normalize(mix(NORMAL, CUSTOM1.xyz, rise));
		VERTEX.y += stands(UV, s.g) * 0.001 * (1.0 - COLOR.b);
	}
	wrap = UV + normalize(UV - 0.5 + 0.0001) * COLOR.b * max(0.0, 0.02 - VERTEX.y) * 2.4;
	float d = distance(VERTEX.xz, held_at.xz);
	VERTEX.y -= sag * d * d;
	at_own = vec3(UV.x - 0.5, 0.0, UV.y - 0.5);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	bool open_ = part < 0.55;
	vec2 spot = (UV - 0.5) * 0.42;
	vec4 s = baked_at(open_ ? vec2(atan(spot.y, spot.x) / TAU, length(spot) / round_) : UV2);
	float melt = s.g;
	float brown = s.r * 1.25;
	vec4 c = texture(cover, UV);
	vec4 g = texture(grain, wrap * 2.6);
	vec4 p = texture(spots, wrap * 2.1);
	float fine = p.b;
	float rim = open_ ? 0.0 : COLOR.r;
	float ball = open_ ? 0.0 : COLOR.g;
	float side = open_ ? 1.0 : COLOR.b;
	float cheese = cheese_on(UV, c, melt) * (1.0 - side);
	float sauce = c.r * MOST * (1.0 - side);

	// Its rim is a tube, and its skin is laid round it, not seen from above: `tube` goes once round the pizza and across the rim, both equally wide
	float u = (UV2.y - 1.0) * round_ / EDGE + 1.0;                                                   // 0 its foot inside, 1 the outermost, more: in under itself
	float on_rim = open_ || part < 0.85 ? 0.0 : smoothstep(-0.04, 0.05, u);
	vec2 tube = vec2(UV2.x, u * 0.0435 / (TAU * round_));
	vec4 lump = texture(paint, wrap * 1.75);
	float leopard = texture(spots, wrap * 3.3 + 0.37).g;
	vec2 puffs = vec2(0.0);
	if (on_rim > 0.0) {
		vec2 t8 = tube * 8.0 + 0.37;
		float there = texture(spots, t8).g;
		puffs = vec2(texture(spots, t8 + vec2(0.012, 0.0)).g, texture(spots, t8 + vec2(0.0, 0.012)).g) - there;      // every blister stands up
		leopard = mix(leopard, there, on_rim);
		g = mix(g, texture(grain, tube * 6.0), on_rim);
		lump = mix(lump, texture(paint, tube * 4.0), on_rim);
		fine = mix(fine, texture(spots, tube * 5.0).b, on_rim);
	}

	// dough: pale and floury, then golden, darkest where it stands up highest and in its blisters
	vec3 raw = dough_skin(lump, kneaded, flour, 1.0 - side);
	raw *= 0.90 + 0.14 * smoothstep(0.15, 0.85, p.r) + 0.06 * smoothstep(0.55, 0.9, leopard);       // pressed out by fingertips
	vec3 bread = mix(vec3(0.80, 0.58, 0.32), vec3(0.86, 0.66, 0.40), smoothstep(0.3, 0.8, fine)) * (0.80 + 0.40 * g.g);
	vec3 col = mix(raw, bread, smoothstep(0.05, 0.8, s.b));
	float crown = on_rim * smoothstep(0.10, 0.50, u) * (1.0 - smoothstep(0.75, 1.35, u));            // the top of the rim, next to the fire
	float halo = smoothstep(0.02, 0.45, leopard);
	float char_ = smoothstep(0.36, 1.0, leopard + 0.16 * (g.g - 0.5));
	float b = brown * (0.36 + 0.16 * rim + 0.26 * ball + 0.20 * crown + 0.14 * (fine - 0.5)) + smoothstep(0.10, 0.50, brown) * (0.16 * halo + char_ * (0.14 + 0.30 * rim + 0.10 * crown)) * (0.75 + 0.5 * ball);
	b = min(b * (1.0 - 0.45 * side), max(0.74, brown * 1.1 - 0.2));
	col = browned(col, b, g.g);
	col = mix(col, FLOUR * 0.92, 0.34 * on_rim * smoothstep(0.55, 0.95, fine + 0.25 * side) * (1.0 - smoothstep(0.35, 0.7, b)) * smoothstep(0.05, 0.5, s.b));      // some flour stays on it
	float soaked = smoothstep(0.02, 0.14, c.r + c.a * 0.3) * (1.0 - side);                          // the sauce draws into it all around
	vec3 wet_hue = texture(hue, UV).rgb;
	float ripe = tomato(wet_hue);
	col = mix(col, col * mix(vec3(0.97, 0.90, 0.78), vec3(0.90, 0.60, 0.40), ripe), soaked * 0.7);

	// sauce: pulp and juice, no flat red
	float red = smoothstep(0.16, 0.42, sauce + (fine - 0.5) * 0.34);
	float pulp = smoothstep(0.35, 0.85, g.b * 0.6 + p.b * 0.5);
	vec3 juice = wet_hue * vec3(0.90, 0.66, 0.66) * mix(0.74, 1.06, pulp) * mix(vec3(1.0), vec3(1.08, 1.30, 1.2), pulp * 0.5) * mix(vec3(1.0), vec3(0.74, 0.56, 0.46), melt);
	juice = mix(wet_hue * mix(0.90, 1.02, pulp) * mix(vec3(1.0), vec3(0.97, 0.90, 0.76), melt), juice, ripe);
	juice = browned(juice, max(0.0, brown - 0.35) * (0.6 + 0.8 * fine), g.b);
	col = mix(col, juice, red);

	// cheese: white where it is thick, golden and see-through where it is thin. It blisters: golden round a brown middle, and fat stands between them
	float white = smoothstep(0.02, 0.42, cheese);
	float thick = smoothstep(0.3, 2.2, cheese);
	vec3 milk = mix(vec3(0.86, 0.60, 0.27), vec3(0.89, 0.75, 0.48), thick) * (0.90 + 0.20 * g.a);
	milk = mix(milk, vec3(0.94, 0.86, 0.69) * (0.88 + 0.22 * g.a), smoothstep(0.1, 0.8, c.a) * smoothstep(0.2, 1.4, cheese));           // mozzarella stays white
	float hill = p.b * 0.35 + leopard * 0.85;
	float freckle = 0.42 * smoothstep(0.18, 0.55, hill) + 0.58 * smoothstep(0.52, 0.98, hill);
	milk = browned(milk, min(brown * (0.16 + 0.84 * freckle), max(0.60, brown - 0.25)), g.a);
	float oil = smoothstep(0.62, 0.86, texture(spots, wrap * 4.7 + 0.11).a) * smoothstep(0.35, 0.8, melt) * white * (1.0 - smoothstep(0.35, 0.75, freckle * brown)) * (1.0 - 0.6 * thick);
	milk = mix(milk, milk * vec3(1.0, 0.74, 0.42), oil * 0.75);
	col = mix(col, mix(milk, milk * col * 1.6, 0.45 * (1.0 - thick)), white);
	col *= 1.0 - 0.42 * smoothstep(0.15, 0.95, c.b) * (1.0 - side);                                  // shade under what lies on it
	col *= 1.0 - 0.34 * smoothstep(0.05, 0.8, s.b) * (1.0 - smoothstep(0.0, 0.16, abs(u - 0.02))) * (1.0 - side);      // and in the fold where the rim begins

	// the relief of sauce and cheese
	const float STEP = 1.0 / 96.0;
	float cell = 420.0 / 96.0;                                                                       // millimetres
	vec2 slope = vec2(stands(UV + vec2(STEP, 0.0), melt) - stands(UV - vec2(STEP, 0.0), melt), stands(UV + vec2(0.0, STEP), melt) - stands(UV - vec2(0.0, STEP), melt)) / (2.0 * cell);
	slope += (vec2(texture(spots, UV * 5.0 + vec2(0.02, 0.0)).b, texture(spots, UV * 5.0 + vec2(0.0, 0.02)).b) - texture(spots, UV * 5.0).b) * 0.30 * max(red * 0.7, white) * (1.0 - side);
	slope += (vec2(texture(grain, wrap * 2.6 + vec2(0.012, 0.0)).b, texture(grain, wrap * 2.6 + vec2(0.0, 0.012)).b) - g.b) * 0.45 * red * (1.0 - white) * (1.0 - on_rim);      // pulp
	slope += (vec2(texture(spots, wrap * 3.3 + vec2(0.382, 0.37)).g, texture(spots, wrap * 3.3 + vec2(0.37, 0.382)).g) - leopard) * 0.55 * white * smoothstep(0.3, 0.8, melt) * (1.0 - on_rim);      // blisters

	// it boils: blisters that swell and fall, eight pictures a second
	float beat = floor(TIME * 8.0) / 8.0;
	vec2 cellp = UV * 34.0;
	vec2 own = fract(sin(vec2(dot(floor(cellp), vec2(127.1, 311.7)), dot(floor(cellp), vec2(269.5, 183.3)))) * 43758.5453);
	float swell = max(0.0, sin(beat * (3.0 + 3.0 * own.x) + own.y * 40.0)) * step(0.5, own.x) * max(white, red * 0.6) * smoothstep(0.35, 0.8, melt) * step(0.01, burns);
	vec2 off = fract(cellp) - 0.3 - 0.4 * own;
	float bubble = clamp(1.0 - length(off) * 2.6, 0.0, 1.0) * swell;
	slope -= normalize(off + 0.0001) * step(0.01, bubble) * 0.5 * swell;
	col = mix(col, col * vec3(1.15, 1.06, 0.92), bubble);

	if (open_) {
		col = crumb(UV, UV2, COLOR.r, COLOR.g, brown, melt, c);
		white = 0.0;
		red = 0.0;
	} else if (part < 0.85 || !FRONT_FACING) {                                                        // its underside: brown spots from the hot stone. A whole one has none, one looks into its top
		white = 0.0;
		red = 0.0;
		slope = vec2(0.0);
		col = s.b < 0.05 ? raw : browned(vec3(0.72, 0.53, 0.30) * (0.85 + 0.3 * g.g), brown * (0.45 + 0.9 * smoothstep(0.45, 0.8, texture(spots, UV * 7.0).b)), g.g);
	}
	col = knifed(col, at);
	vec3 n = normalize(normalize(up) - vec3(slope.x, 0.0, slope.y) * 1.5 * (1.0 - side));
	vec3 round_way = vec3(-at_own.z, 0.0, at_own.x) / max(length(at_own.xz), 0.001);                 // blisters on the rim lean along it and across it
	n = normalize(n - (round_way * puffs.x + cross(round_way, normalize(up)) * puffs.y) * 0.9 * on_rim * smoothstep(0.1, 0.6, s.b));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 face = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float shine = max(white * (0.35 + 0.65 * smoothstep(0.2, 0.7, melt)), red * mix(0.8, 0.45, melt));
	shine *= 1.0 - 0.6 * smoothstep(0.7, 1.0, brown);
	if (!open_) {
		col *= mix(vec3(1.0), rounded(n.y), 0.75 * on_rim);
		col = mix(col, vec3(1.0, 0.90, 0.74), mirrors(at, face, CAMERA_POSITION_WORLD, 70.0) * (0.60 * shine + 0.25 * oil));
		col = mix(col, col * vec3(1.35, 1.25, 1.1), mirrors(at, face, CAMERA_POSITION_WORLD, 14.0) * 0.5 * on_rim * smoothstep(0.2, 0.8, s.b) * (1.0 - red) * (1.0 - white));
	}
	EMISSION = col * (oven_light(at, face, TIME) + hot_clay(face) * 0.30) + vec3(1.0, 0.66, 0.34) * oven_glint(at, face, CAMERA_POSITION_WORLD) * shine * 0.7;
	ALBEDO = by_the_fire(col);
	SPECULAR = max(0.25 * (1.0 - s.b), 0.35 * shine);
	ROUGHNESS = mix(0.55, 0.38, max(shine, s.b));
	IRRADIANCE = vec4(0.36, 0.24, 0.14, min(1.0, burns * 4.0));                          // in the oven its own light, outside the evening's
}
