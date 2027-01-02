// see ground.gdshader (near, out of a tile's own tables) and ground_far.gdshader (out of the overview)
#include "light.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tile_n : filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef PLAIN
uniform sampler2DArray layers : filter_linear, repeat_disable; // dry leaves, wet leaves, moss, gravel
#else
uniform sampler2D layers : filter_linear, repeat_disable;
#endif
uniform sampler2D more_ : filter_linear, repeat_disable;       // bare, damp, how free, how much sky
uniform sampler2D high : filter_linear, repeat_disable;       // this tile's own ground
uniform vec4 tile;                                            // where it begins, how high its zero lies, how many cells
uniform vec2 starts = vec2(-2.0, -1.0);
uniform vec2 ends = vec2(1e6, 2e6);
const float WIDE = 1.5;
varying vec3 at;

/// the middle colour of a pile. A uniform vec3[6] arrives black in Compatibility, so it is the smallest of its pictures
vec3 mean(int i) {
	return textureLod(tiles, vec3(0.5, 0.5, float(i)), 20.0).rgb;
}

vec2 in_tile(vec2 xz) {
	return ((xz - tile.xy) / 32.0 * (tile.w - 2.0) + 1.0) / tile.w;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef PLAIN
	at.y = bed_at(at.xz).r + min(at.y, 0.0);                     // under 0: the hem that hangs down at a sheet's edge
#else
	at.y = textureLod(high, in_tile(at.xz), 0.0).r + tile.z + min(at.y, 0.0);
#endif
	VERTEX = at - vec3(0.0, drop(at.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz), 0.0) - MODEL_MATRIX[3].xyz;
}

vec2 stray(float k) {
	return fract(vec2(sin(k * 127.1 + 3.1), sin(k * 311.7 + 1.7)) * 43758.5453);
}

varying float gate;
varying float sunny;                                          // right at a trunk the sky's light is shut out, but the sun reaches the earth as it reaches the bark: or a sunlit foot seems to hover over a black hole

void fragment() {
	float away = length(at.xz - CAMERA_POSITION_WORLD.xz);
	if (gone(FRAGCOORD.xy, away, starts, ends)) {
		discard;
	}
	vec4 s = spot_at(at.xz);
	vec2 bed = bed_at(at.xz);
#ifdef PLAIN
	vec4 lie = textureLod(layers, in_spot(at.xz), 0.0);
	vec2 more = vec2(s.b, 0.5);
	vec2 free_ = s.gr;
	vec2 CELL = vec2(0.35, 0.0);
	vec3 side = normalize(vec3(bed_at(at.xz - CELL.xy).r - bed_at(at.xz + CELL.xy).r, 0.7, bed_at(at.xz - CELL.yx).r - bed_at(at.xz + CELL.yx).r));
#else
	vec2 t = in_tile(at.xz);
	vec4 lie = textureLod(layers, t, 0.0);
	vec4 o = textureLod(more_, t, 0.0);
	vec2 more = o.rg;
	vec2 free_ = o.ba;
	vec2 CELL = vec2(1.0 / tile.w, 0.0);
	vec2 here = textureLod(high, t, 0.0).rg;
	bed.g = here.g;
	vec3 side = normalize(vec3(textureLod(high, t - CELL.xy, 0.0).r - textureLod(high, t + CELL.xy, 0.0).r, 64.0 / (tile.w - 2.0), textureLod(high, t - CELL.yx, 0.0).r - textureLod(high, t + CELL.yx, 0.0).r));
#endif
	float up_ = smoothstep(0.20, 0.42, bed.g + 0.10 * sin(at.x * 2.1 + 1.3 * sin(at.z * 1.7)));      // gravel is the brook's; up in the wood the same number means a road's trodden earth
	// how green with low plants: up to .5 single ones over brown ground, from there to 1 a meadow's turf closes. In the water the same number is its rush
	float sward = s.a * smoothstep(0.12, 0.3, bed.g);
	float turf = smoothstep(0.45, 0.85, sward + (0.20 * (textureLod(gaps, at.xz * 0.31, 1.0).g - 0.5) + 0.22 * (textureLod(gaps, at.xz * 1.3, 1.0).g - 0.5)) * smoothstep(0.1, 0.5, sward));
	float w[8] = float[](0.30 * (1.0 - turf), lie.r, lie.g, lie.b, lie.a * (1.0 - up_), more.x, lie.a * up_, turf);
	float gold = gold_at(at.xz);
#ifdef PLAIN
	w[5] = max(more.x - w[6], 0.0);                              // the overview says with one number what is bare or trodden
#endif
	// far away the piles are told apart by their share alone
	vec2 uv = at.xz / WIDE;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float l = textureLod(gaps, at.xz * 0.047 + 0.2, 1.0).g * 9.0 + sin(at.x * 0.9 + 1.7 * sin(at.z * 0.63)) * 0.9;
	float la = floor(l);
	float lf = smoothstep(0.35, 0.65, fract(l));
	vec2 oa = stray(la);
	vec2 ob = stray(la + 1.0);
	float best = -1.0;
	float next = -1.0;
	vec3 col = vec3(0.0);
	vec2 bump = vec2(0.0);
	float what = 0.0;
	for (int i = 0; i < 8; i++) {
		if (w[i] < 0.04) {
			continue;
		}
#ifdef PLAIN
		if (away > 62.0) {                                     // out there only its colour is left
			break;
		}
#endif
		vec4 a = lf < 0.999 ? textureGrad(tiles, vec3(uv + oa, float(i)), dx, dy) : vec4(0.0);
		vec4 b = lf > 0.001 ? textureGrad(tiles, vec3(uv + ob, float(i)), dx, dy) : vec4(0.0);
		bool second = a.a * (1.0 - lf) < b.a * lf;
		vec4 c = second ? b : a;
		float h = w[i] * 1.25 + c.a * 0.55 * smoothstep(0.0, 0.25, w[i]);
		if (h > best) {
			next = best;
			best = h;
			col = c.rgb;
			what = float(i);
			vec3 n = textureGrad(tile_n, vec3(uv + (second ? ob : oa), float(i)), dx, dy).rgb;
			bump = n.xy * 2.0 - 1.0;
		} else {
			next = max(next, h);
		}
	}
#ifdef PLAIN
	if (away > 50.0) {
		vec3 c = vec3(0.0);
		float all = 0.0;
		for (int i = 0; i < 8; i++) {
			c += mean(i) * w[i] * w[i];
			all += w[i] * w[i];
		}
		col = mix(col, c / all * 0.9, smoothstep(50.0, 61.0, away));
		best = mix(best, next + 1.0, smoothstep(50.0, 61.0, away));
		what = 0.0;
	}
#endif
	float d = length(at - CAMERA_POSITION_WORLD);
	col *= mix(0.62, 1.0, smoothstep(0.0, 0.07, best - next));                       // the lower pile lies in the upper one's shade
	float tone = textureLod(gaps, at.xz * 0.021, 2.0).g;
	col *= 0.80 + 0.45 * tone;                                                        // no two places are of the same brown
	// dry humus in the open pales, in the shade it stays dark
	col *= mix(vec3(1.0), vec3(1.30, 1.42, 1.60), smoothstep(0.55, 0.9, free_.y) * (1.0 - wood_wet.x) * step(what, 0.5) * step(best, 50.0));
	if (what > 6.5) {
		col *= mix(vec3(0.94, 0.99, 0.82), vec3(1.20, 1.05, 1.06), gold);
#ifndef PLAIN
		vec2 q = at.xz + (vec2(textureLod(gaps, at.xz * 0.9, 1.0).g, textureLod(gaps, at.zx * 0.9 + 0.3, 1.0).g) - 0.5) * 0.34;
		col *= 1.0 + trodden(q, CAMERA_POSITION_WORLD).r * (0.10 + 0.40 * clamp((1.0 - free_.x) / 0.28, 0.0, 1.0));      // trodden blades show their paler side, the more the higher they stood
#endif
	}
	// where blades are no longer drawn one by one the ground itself is green with them, the more the flatter one looks across it
	float green = min(sward * 2.0, 1.0) * (1.0 - turf) * smoothstep(8.5, 17.0, away);
	if (green > 0.01) {
		float flat_ = clamp((CAMERA_POSITION_WORLD.y - at.y) / max(length(at - CAMERA_POSITION_WORLD), 0.1), 0.05, 1.0);
		float tuft = textureLod(gaps, at.xz * 0.43, max(log2(away * 0.12), 0.0)).g;
		float cover = clamp(1.0 - pow(1.0 - 0.26 * green, 0.45 / flat_), 0.0, 1.0);
		col = mix(col, vec3(0.190, 0.208, 0.050) * (0.50 + 1.0 * tuft), smoothstep(0.0, 1.0, cover + (tuft - 0.5) * 1.3 * (1.0 - 0.7 * cover)) * 0.88);
	}
	if (turf > 0.01) {                                             // high grass from afar: tips in the light, dark between them, and wind going over it
		float m = max(log2(away * 0.10), 0.0);
		float tuft = textureLod(gaps, at.xz * 0.37, m).g * 0.6 + textureLod(gaps, at.xz * 0.11 + 0.4, max(m - 1.5, 0.0)).g * 0.4;
		vec3 blades = mix(vec3(0.150, 0.195, 0.048), vec3(0.285, 0.262, 0.112), clamp(0.18 + 0.72 * gold + 0.25 * (tuft - 0.5), 0.0, 1.0));
		col = mix(col, blades * (0.58 + 0.72 * tuft) * (0.94 + 0.16 * waves_at(at.xz)), turf * smoothstep(3.0, 34.0, away));
	}
	float depth = max(-bed.g, 0.0);
	float over = bed.g;
	if (what > 4.5 && what < 5.5) {                                                                 // grey mud belongs to the brook; bare earth up in the wood is brown
		col = mix(col, col * mean(0) / max(mean(5), vec3(0.01)), 0.8 * smoothstep(0.3, 0.9, over));
	}
	float edge = smoothstep(0.20, 0.03, over + 0.09 * (tone - 0.5) + 0.06 * (textureLod(gaps, at.xz * 0.31, 1.0).g - 0.5));      // earth drinks: a dark band above the water
	float soaked = max(max(wood_wet.x, edge), smoothstep(0.0, 0.05, depth) + more.y * 0.15 * (1.0 - step(2.5, what) * step(what, 3.5)));
	col *= mix(vec3(1.0), what > 2.5 && what < 3.5 ? vec3(0.80, 0.98, 0.66) : vec3(0.60, 0.57, 0.55), clamp(soaked, 0.0, 1.0));
	col *= free_.x;
	vec3 face = normalize(side + vec3(bump.x, 0.0, bump.y) * 1.1 * exp(-d * 0.05));
	NORMAL = normalize(mat3(VIEW_MATRIX) * face);
	float open = free_.y * (0.35 + 0.65 * free_.x);
	gate = under_crowns(at, CAMERA_POSITION_WORLD);
	sunny = pow(max(free_.x, 0.3), -0.7 * (1.0 - turf));
	col = by_dark(col);
	ALBEDO = col;
	vec3 shine = vec3(0.0);
	if (soaked > 0.1) {
		vec3 see = normalize(CAMERA_POSITION_WORLD - at);
		shine = wood_up * 0.10 * open * soaked * pow(1.0 - max(dot(see, face), 0.0), 3.0);
	}
	EMISSION = col * from_sky(face, open) + shine;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * leaked(ATTENUATION, gate) * wood_sun * sunny;
}
