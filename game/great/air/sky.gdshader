// What shows through the gaps of the roof, and over a hill: the blue that pales towards its rim, heaps of cloud with flat dark floors, veils, a grey lid, the glow
// in the west, sun and moon, square stars. All of it goes with the weather of the hour (air.gd).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "light.gdshaderinc"
uniform vec3 top = vec3(0.3, 0.46, 0.7);
uniform vec3 rim = vec3(0.68, 0.78, 0.84);
uniform vec3 west = vec3(0.9);                                 // the rim under the sun
uniform vec3 lit = vec3(1.0);                                  // a cloud's bright side
uniform vec3 dim = vec3(0.5, 0.55, 0.6);                       // and its dark one
uniform vec3 real_sun = vec3(0.0, 1.0, 0.0);                   // also when it is under the land
uniform vec3 moon = vec3(0.0, -1.0, 0.0);
uniform vec4 state = vec4(0.0);                                // heaps, grey lid, veil, how dark the clouds are
uniform float night = 0.0;
uniform float turn = 0.0;                                      // how far the stars have turned
uniform float wall = 1.0;                                      // 1: behind the last tree there is still more wood
uniform float flash = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, -0.99999, 1.0);
}

float luck(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 stars(vec3 way) {
	float a = turn;
	// round the pole, 46.7 degrees over the north
	vec3 pole = vec3(0.0, 0.728, -0.686);
	vec3 w = way * cos(a) + cross(pole, way) * sin(a) + pole * dot(pole, way) * (1.0 - cos(a));
	vec3 k = abs(w);
	vec2 q = k.y > max(k.x, k.z) ? w.xz / k.y : k.x > k.z ? w.yz / k.x + 7.0 : w.xy / k.z + 17.0;
	vec2 p = q * 62.0;
	vec2 cell = floor(p);
	float n = luck(cell);
	float river = exp(-pow(dot(w, normalize(vec3(0.6, 0.35, 0.72))) * 4.2, 2.0));      // the milky way
	float much = 0.045 + 0.05 * river;
	vec2 at = vec2(luck(cell + 3.1), luck(cell + 9.7)) * 0.7 + 0.15;
	float big = mix(0.085, 0.16, pow(luck(cell + 5.3), 3.0));
	vec2 o = abs(p - cell - at);
	float in_ = step(max(o.x, o.y), big) * step(1.0 - much, n);
	float shine = mix(0.25, 1.0, pow(luck(cell + 1.7), 2.0)) * (0.85 + 0.15 * sin(wood_wet.w * 2.0 + n * 400.0));
	vec3 tint = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.90, 0.75), luck(cell + 12.0));
	float milk = river * (0.35 + 0.65 * textureLod(wood_sky, (w.xy + w.zx * 0.7) * 0.42, 1.0).r) * 0.045;
	return tint * in_ * shine * 0.9 + vec3(0.75, 0.85, 1.0) * milk;
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 way = normalize(mat3(INV_VIEW_MATRIX) * v.xyz);
	float up = way.y;
	float s = max(dot(way, real_sun), 0.0);
	float side = dot(normalize(way.xz + vec2(1e-5)), normalize(real_sun.xz + vec2(1e-5))) * 0.5 + 0.5;      // towards the sun along the rim
	float low = exp(-max(up, 0.0) * 4.2);
	vec3 blue = mix(top, rim, low);
	blue = mix(blue, west, exp(-max(up, 0.0) * 6.5) * pow(side, 3.0) * smoothstep(0.62, 0.05, real_sun.y));
	blue += west * (0.20 * pow(s, 12.0) + 0.35 * pow(s, 140.0)) * (1.0 - night) * smoothstep(-0.12, 0.02, real_sun.y);
	if (night > 0.0) {
		blue += stars(way) * night * smoothstep(0.02, 0.20, up);
		float m = dot(way, moon);
		vec3 a = normalize(cross(moon, vec3(0.0, 1.0, 0.0)));
		vec2 q = vec2(dot(way, a), dot(way, cross(a, moon))) / 0.019;
		float disc = smoothstep(1.06, 0.94, length(q)) * step(0.0, m);
		float seas = smoothstep(0.50, 0.72, textureLod(wood_sky, q * 0.045 + 0.13, 2.0).r);
		blue = mix(blue, vec3(0.86, 0.90, 0.92) * mix(1.0, 0.72, seas), disc * night);
		blue += vec3(0.22, 0.30, 0.42) * night * (0.55 * pow(max(m, 0.0), 220.0) + 0.16 * pow(max(m, 0.0), 24.0)) * (1.0 - disc);
	}
	vec3 disc_ = mix(vec3(1.0, 0.70, 0.42), vec3(1.0), smoothstep(0.02, 0.35, real_sun.y));
	blue = max(blue, disc_ * 1.25 * smoothstep(0.99955, 0.99975, s) * step(-0.01, real_sun.y));
	vec3 col = blue;
	float d = max(up, 0.012);
	// veils, high up
	if (state.z > 0.01) {
		vec2 p = way.xz / (d + 0.06) * 6500.0 - wood_cloud.xy * -0.6;
		float n = textureLod(wood_sky, p / 21000.0, 0.0).b * 0.75 + textureLod(wood_sky, p / 8200.0 + 0.4, 0.0).b * 0.25;
		float veil = smoothstep(1.0 - state.z * 0.95, 1.25 - state.z * 0.6, n) * 0.62 * smoothstep(0.0, 0.10, up);
		col = mix(col, mix(lit, rim, 0.35), veil);
	}
	// heaps: looked through in steps from their flat floor to their round tops
	vec3 to = wood_sun_to;
	float much = state.x;
	if (much > 0.01 && up > 0.01) {
		float tall = mix(260.0, 620.0, much);
		ivec2 dot_ = ivec2(FRAGCOORD.xy);
		float shuffle = (noise_dot(FRAGCOORD.xy * 0.5) + float((dot_.x & 1) + 2 * (dot_.y & 1))) * 0.25;
		float free = 1.0;
		vec3 sum = vec3(0.0);
		float far = exp(-wood_drops.w / d / mix(26000.0, 42000.0, wood_haze.z));              // the far ones drown in the rim
		int steps = int(mix(7.0, mix(22.0, 9.0, smoothstep(0.08, 0.6, up)), wood_haze.z));      // through the gaps of the roof nobody sees more than seven; over a hill the far ones would be combed
		for (int i = 0; i < steps && free > 0.03; i++) {
			float h = (float(i) + shuffle) / float(steps);
			vec2 p = CAMERA_POSITION_WORLD.xz + way.xz / d * (wood_drops.w + h * tall);
			float bulge = textureLod(wood_sky, (p + wood_cloud.xy + vec2(h * 310.0, h * -470.0) * (1.0 + 0.9 * wood_haze.z)) / 2600.0, 2.6 * wood_haze.z).g;      // other bulges at every height, or their walls are streaks
			float n = heap_at(p, much) - h * h * 0.34 - (1.0 - bulge) * (0.05 + 0.17 * h);
			if (n > 0.0) {
				float thick = clamp(n * 9.0, 0.0, 1.0);
				float a = thick * 0.85;
				float behind = heap_at(p + to.xz / max(to.y, 0.25) * 260.0, much) - 0.1 * h;      // what lies between it and the sun
				float bright = clamp(0.28 + 0.75 * h + 0.9 * exp(-max(behind, 0.0) * 9.0) - 0.55 * smoothstep(0.02, 0.30, n) * (1.0 - h), 0.0, 1.0);
				bright = mix(bright, 1.0, 0.5 * pow(s, 8.0) * (1.0 - thick));      // thin edges before the sun glow
				vec3 c = mix(dim * mix(1.0, 0.36, state.w), lit * mix(1.0, 0.46, state.w), bright * bright * (3.0 - 2.0 * bright));
				a = steps > 7 ? 1.0 - pow(1.0 - a, 7.0 / float(steps)) : a;
				sum += free * a * c;
				free *= 1.0 - a;
			}
		}
		vec3 heap = sum + free * col;
		col = mix(col, heap, far * smoothstep(0.01, 0.06, up));
		col = mix(col, mix(rim, dim, 0.35 + 0.35 * state.w), (1.0 - far) * much * 0.75);
	}
	// the grey lid
	if (state.y > 0.01) {
		vec2 p = way.xz / (d + 0.10) * 900.0;
		float n = textureLod(wood_sky, (p + wood_cloud.xy) / 7000.0, 1.0).b * 0.55 + textureLod(wood_sky, (p + wood_cloud.xy * 1.15) / 2700.0, 1.0).r * 0.25 + 0.1;
		vec3 c = mix(mix(dim, rim, 0.62), lit, 0.30) * mix(0.80, 1.14, n) * mix(1.0, 0.42, state.w);
		c = mix(c, c * 1.10, exp(-max(up, 0.0) * 5.0));
		col = mix(col, c, state.y * 0.97);
	}
	col = mix(col, mix(mix(rim, west, pow(side, 3.0) * smoothstep(0.62, 0.05, real_sun.y)), mix(dim, rim, 0.6) * mix(1.0, 0.5, state.w), max(state.y, state.w)), exp(-max(up, 0.0) * 26.0));      // at its very rim all of it runs together
	col += vec3(0.5, 0.56, 0.72) * flash;
	// mist seen from under it, and the wood that goes on behind its last drawn tree
	if (wood_mist.x > 0.0002) {
		float way_out = clamp((1.0 - (CAMERA_POSITION_WORLD.y - wood_mist.z)) / max(up, 0.01), 0.0, 400.0);
		col = mix(wood_white + wood_glow * 0.9 * pow(max(dot(way, wood_sun_to), 0.0), 4.0), col, exp(-wood_mist.x * way_out));
	}
	// what lies behind the last tree and the last ground that are drawn: more wood, and under the eye's level its floor
	float edge = 0.075 + 0.035 * textureLod(gaps, vec2(atan(way.x, way.z) * 1.9, 0.3), 1.0).g;
	float behind = wall * smoothstep(edge + 0.02, edge - 0.01, up);
	if (behind > 0.0) {
		vec3 mean = mix(wood_down, wood_up, 0.5);
		float down = max(CAMERA_POSITION_WORLD.y - wood_mist.z + wood_mist.y, 0.5) / max(-up, 0.0001);
		float goes = smoothstep(0.0, -0.004, up);
		vec3 wood_ = mix(by_dark(vec3(0.046, 0.060, 0.028)) * mean * 0.8 + wood_sun * vec3(0.004, 0.006, 0.002), by_dark(vec3(0.088, 0.060, 0.038)) * wood_up * 0.5, goes);
		// a low sun glitters through the far trunks and lights the leaves round it
		float hole = smoothstep(0.42, 0.72, textureLod(gaps, vec2(atan(way.x, way.z) * 5.0, up * 4.0 + 0.2), 0.0).r);
		wood_ += west * (1.0 - night) * smoothstep(-0.03, 0.03, real_sun.y) * (1.0 - state.y) * (1.0 - goes) * (hole * (1.8 * pow(s, 500.0) + 0.50 * pow(s, 50.0)) + 0.10 * pow(s, 16.0));
		vec4 air = air_to(CAMERA_POSITION_WORLD + way * mix(250.0, clamp(down, 40.0, 250.0), goes), CAMERA_POSITION_WORLD);
		col = mix(col, mix(wood_, air.rgb, air.a), behind);
	}
	ALBEDO = shown(col);
}
