// The forest floor: six piles of real things (earth, dry leaves, wet leaves, moss, gravel, mud), each with its height, so that whatever
// lies higher at a spot wins and edges are leaf by leaf. No tile is seen to repeat: every patch takes its piece of it from somewhere else.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
#include "light.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tile_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D layers : filter_linear, repeat_disable;      // dry leaves, wet leaves, moss, gravel
uniform sampler2D more_ : filter_linear, repeat_disable;       // bare, damp, how free, how much sky
uniform sampler2D high_map : filter_linear, repeat_disable;
const float WIDE = 1.5;
varying vec3 at;
varying vec2 more_v;
varying vec2 free_v;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	more_v = UV;
	free_v = UV2;
}

vec2 stray(float k) {
	return fract(vec2(sin(k * 127.1 + 3.1), sin(k * 311.7 + 1.7)) * 43758.5453);
}

varying float gate;

void fragment() {
	vec4 lie = COLOR;
	vec2 more = more_v;
	vec2 free_ = free_v;
	vec3 side = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	if (max(abs(at.x), abs(at.z)) < 31.4) {                    // the piece itself has it all finer than its triangles are
		vec2 t = at.xz / 64.0 + 0.5;
		lie = textureLod(layers, t, 0.0);
		vec4 o = textureLod(more_, t, 0.0);
		more = o.rg;
		free_ = o.ba;
		const float CELL = 1.0 / 1024.0;
		side = normalize(vec3(textureLod(high_map, t - vec2(CELL, 0.0), 0.0).r - textureLod(high_map, t + vec2(CELL, 0.0), 0.0).r, 0.125, textureLod(high_map, t - vec2(0.0, CELL), 0.0).r - textureLod(high_map, t + vec2(0.0, CELL), 0.0).r));
	}
	float w[6] = float[](0.30, lie.r, lie.g, lie.b, lie.a, more.x);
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
	for (int i = 0; i < 6; i++) {
		if (w[i] < 0.04) {
			continue;
		}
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
	float d = length(at - CAMERA_POSITION_WORLD);
	col *= mix(0.62, 1.0, smoothstep(0.0, 0.07, best - next));                       // the lower pile lies in the upper one's shade
	float tone = textureLod(gaps, at.xz * 0.021, 2.0).g;
	col *= 0.80 + 0.45 * tone;                                                        // no two places are of the same brown
	float depth = textureLod(spot, clamp(in_spot(at.xz), 0.001, 0.999), 0.0).b;
	float over = max(abs(at.x), abs(at.z)) < 31.4 ? textureLod(high_map, at.xz / 64.0 + 0.5, 0.0).g : 1.0;
	float edge = smoothstep(0.20, 0.03, over + 0.09 * (tone - 0.5) + 0.06 * (textureLod(gaps, at.xz * 0.31, 1.0).g - 0.5));      // earth drinks: a dark band above the water
	float soaked = max(max(wood_wet.x, edge), smoothstep(0.0, 0.05, depth) + more.y * 0.15 * (1.0 - step(2.5, what) * step(what, 3.5)));
	col *= mix(vec3(1.0), what > 2.5 && what < 3.5 ? vec3(0.95, 1.25, 0.90) : vec3(0.60, 0.57, 0.55), clamp(soaked, 0.0, 1.0));
	col *= free_.x;
	vec3 face = normalize(side + vec3(bump.x, 0.0, bump.y) * 1.1 * exp(-d * 0.05));
	NORMAL = normalize(mat3(VIEW_MATRIX) * face);
	float open = free_.y * (0.35 + 0.65 * free_.x);
	gate = sun_through(at);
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
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * gate * wood_sun;
}
