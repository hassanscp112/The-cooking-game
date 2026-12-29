// Grass and flowers that stand near the eye. One mesh of a few thousand cards lies before the eye; its rows and columns wrap round as one walks, so every spot of the hills
// always has the same plant and nothing is kept in memory for it. The map of flowers (flowers.gdshaderinc) says what blooms there, `lies` where it is short or bare.
// Corner: x across (-1 to 1), y up (0 to 1), z which of the plant's cards; UV2: its place in the mesh. It is drawn after the ink lines and takes none.
// After an idea of the farm meadow (lands/meadow/carpet.gdshader), with flowers that open and shut.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#include "../light.gdshaderinc"
#include "breeze.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(8.0, 4.0);
uniform sampler2D ground : filter_linear, repeat_disable;     // heights
uniform sampler2D bloom : filter_linear, repeat_disable;
uniform sampler2D lies : filter_linear, repeat_disable;
uniform sampler2D faces : filter_linear, repeat_disable;
uniform float gap = 0.34;
uniform float many = 96.0;                                    // plants along each side of the mesh
uniform float ahead = 13.0;                                  // its middle lies so far before the eye
uniform float broad = 1.0;                                   // far off one card stands for several plants
uniform float from = 0.0;                                    // a second, looser mesh begins where the first one ends
uniform float awake = 1.0;
uniform float night = 0.0;
uniform vec4 opened[4];                                      // the pictures of each colour (red, yellow, white, blue) while they are open
uniform vec4 closed[4];                                      // and shut; of the yellow drifts the night's flowers in z and w
uniform vec4 sizes[4];                                       // height and width of the first kind of each colour, then of the second
uniform vec4 grasses = vec4(0.0, 1.0, 2.0, 3.0);
uniform vec4 lawn = vec4(4.0, 5.0, 4.0, 5.0);
uniform vec4 bank = vec4(7.0, 23.0, 26.0, 7.0);               // by the water
uniform vec3 hue = vec3(1.0);
uniform vec3 damp = vec3(0.80, 0.98, 0.86);
uniform vec3 dry = vec3(1.18, 1.08, 0.84);
uniform float tall_grass = 0.40;
uniform float plain = 0.0;
varying vec3 at;
varying vec3 mine;
varying vec3 face;
varying float up;
varying float tall;
varying float open;

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float one_of(vec4 v, float k) {
	int i = int(k * 3.999);
	return v[i];
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 f = -INV_VIEW_MATRIX[2].xyz;
	vec2 fwd = f.xz / max(length(f.xz), 0.25);
	vec2 mid = eye.xz + fwd * ahead;
	vec2 cell = UV2 + many * floor((mid / gap - UV2) / many + 0.5);
	vec4 luck = vec4(h1(cell), h1(cell + 57.0), h1(cell + 113.0), h1(cell + 211.0));
	vec2 foot = (cell + 0.5 + (luck.xy - 0.5) * 0.9) * gap;
	vec2 uv = foot / NEAR_WIDE + 0.5;
	vec4 m = textureLod(lies, uv, 0.0);
	vec4 b = textureLod(bloom, uv, 0.0);
	vec4 fc = textureLod(faces, uv, 0.0);
	vec2 off = abs(foot - mid) / (many * gap * 0.5);
	float d = distance(foot, eye.xz);
	float stays = smoothstep(1.0, 0.80, max(off.x, off.y)) * (from > 0.0 ? smoothstep(from, from + 4.0, d) : smoothstep(0.35, 1.5, d));
	float n = textureLod(gusts, foot * 0.031 + 0.17, 0.0).r;
	float n2 = textureLod(gusts, foot * 0.047 + 0.61, 0.0).r;
	float wet = clamp((0.90 - fc.b) * 3.2, 0.0, 1.0);
	// which one: a flower of the colour that lies here, or grass
	float shorn = smoothstep(0.35, 0.75, m.b + (luck.z - 0.5) * 0.3);
	b *= (1.0 - 0.9 * shorn) * (0.30 + 1.25 * smoothstep(0.40, 0.60, textureLod(gusts, foot * 0.021 + 0.13, 0.0).r * 0.55 + textureLod(gusts, foot * 0.077 + 0.71, 0.0).r * 0.45));      // clump() of flowers.gdshaderinc
	float all = b.r + b.g + b.b + b.a;
	float pick = luck.z * max(all, 1.18);
	int kind = pick < b.r ? 0 : (pick < b.r + b.g ? 1 : (pick < b.r + b.g + b.b ? 2 : (pick < all ? 3 : 4)));
	vec2 s = vec2(tall_grass, 0.58);
	float pic = one_of(grasses, fract(luck.w * 7.7));
	mine = hue * mix(mix(vec3(1.0), dry, smoothstep(0.40, 0.64, n * 0.5 + n2 * 0.5)), damp, wet);
	if (kind < 4) {
		float shut = step(awake, 0.08 + 0.84 * fract(luck.x * 5.3 + luck.w));     // each one opens at its own minute
		bool second = n2 + (luck.w - 0.5) * 0.16 > 0.5;                              // two kinds of every colour, each keeps to its own places
		vec4 o = opened[kind];
		vec4 c = closed[kind];
		pic = second ? (fract(luck.w * 3.1) > 0.5 ? o.z : o.w) : (fract(luck.w * 3.1) > 0.5 ? o.x : o.y);
		s = second ? sizes[kind].zw : sizes[kind].xy;
		if (shut > 0.5) {
			pic = second ? c.y : c.x;
		}
		if (kind == 1 && night > 0.08 + 0.84 * luck.y) {
			pic = luck.w > 0.5 ? c.z : c.w;
			s = vec2(0.56, 0.60);
		}
		mine = vec3(1.0);
	} else if (shorn > 0.5) {
		pic = one_of(lawn, luck.w);
		s = vec2(0.19, 0.27);
		mine *= vec3(1.02, 1.0, 0.95);
		if (luck.x > 0.90 && n2 > 0.44) {                                               // daisies grow in the short grass, too
			pic = 17.0;
			s = vec2(0.16, 0.30);
		}
	}
	if (m.g > 0.10 && m.g < 0.50 && m.a < 0.05) {            // iris leaves, narcissus and rushes at the water's edge
		pic = one_of(bank, luck.w);
		s = vec2(0.62, 0.52);
		mine = vec3(0.95, 1.0, 0.95);
	}
	float cover = (1.0 - smoothstep(0.30, 0.52, m.r)) * (1.0 - smoothstep(0.42, 0.6, m.g)) * mix(0.97, 0.75, shorn);
	float grown = (0.74 + 0.52 * fract(luck.x * 7.3 + luck.y)) * (0.78 + 0.40 * n) * stays * mix(1.0, 0.7, smoothstep(0.05, 0.3, m.r));
	tall = s.x * grown;
	if (luck.y * 0.999 > cover || stays < 0.02 || max(abs(foot.x), abs(foot.y)) > 254.0) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		at = VERTEX;
	} else {
		float y = textureLod(ground, (foot / NEAR_WIDE * 1024.0 + 512.5) / 1025.0, 0.0).r;
		float a = luck.w * 6.28318;
		vec2 e1 = vec2(cos(a), sin(a));
		vec2 e2 = vec2(cos(a + 1.9), sin(a + 1.9));
		float half_ = s.y * 0.5 * broad;
		// the second card begins where the first one ends, like an open book: seen from above two that go through each other would be a cross
		vec2 p = foot + (VERTEX.z < 0.5 ? e1 * VERTEX.x : e1 + e2 * (VERTEX.x + 1.0)) * half_;
		y += dot(p - foot, -(fc.rg * 2.0 - 1.0) / max(sqrt(max(1.0 - dot(fc.rg * 2.0 - 1.0, fc.rg * 2.0 - 1.0), 0.0)), 0.3)) ;      // it follows the hillside
		float g = gust(foot);
		float t = TIME * 2.1 + foot.x * 1.3 + foot.y * 0.9;
		float bend = VERTEX.y * VERTEX.y * tall * breeze.z;
		p += (breeze.xy * (0.10 + 0.50 * g) + vec2(sin(t), cos(t * 0.83)) * (0.05 + 0.06 * g)) * bend;
		at = vec3(p.x, y - 0.03 + VERTEX.y * tall - 0.14 * g * bend, p.y);
		mine *= (0.84 + 0.32 * luck.x) * (1.0 + 0.34 * breeze.z * (g - 0.35) * VERTEX.y);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	}
	face = normalize(vec3(fc.r * 2.0 - 1.0, 0.75, fc.g * 2.0 - 1.0));
	open = fc.b;
	up = UV.y;
	UV = (vec2(mod(pic, cells.x), floor(pic / cells.x)) + mix(vec2(0.5 / 128.0), vec2(127.5 / 128.0), vec2(UV.x, 1.0 - UV.y))) / cells;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.40) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(at - eye);
	vec3 col = mix(c.rgb, vec3(0.42), plain) * mine;
	float free = sun_free(at, up * tall + 0.25);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0);
	float low = mix(mix(0.95, 0.55, clamp(tall * 2.0, 0.0, 1.0)), 1.0, smoothstep(0.0, 0.6, up));       // tall grass is dark down at its foot
	low = mix(low, 1.0, smoothstep(0.45, 0.85, -look.y));                                                   // but not where one looks down on it
	vec3 to = normalize(face - look * 0.2);
	col *= (from_sky(vec3(0.0, 1.0, 0.0)) * open + from_sun(to, free) + sun_light * vec3(1.05, 1.0, 0.60) * through * free * 0.50) * low + from_fire(at, vec3(0.0, 1.0, 0.0));
	ALBEDO = through_air(col, at, eye);
	ALPHA = 1.0;
}
