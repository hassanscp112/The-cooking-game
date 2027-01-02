shader_type spatial;
// Trees further away: pictures of the near ones from eight sides, always turned to whoever looks. Each instance is one square of the land and reads by itself which tree stands there.
render_mode ambient_light_disabled, specular_disabled, fog_disabled, cull_disabled, shadows_disabled;
#define LAND
#include "res://grey.gdshaderinc"
#include "res://wood.gdshaderinc"
uniform sampler2D trees : filter_nearest, repeat_disable;
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform int rank;                                // only trees of this one: each is drawn by one table alone
uniform float cell;                              // metres to a square,
uniform float ends;                              // and how far they are seen
varying vec3 tree;
varying highp vec3 at;
varying vec2 on;
varying float much;
varying float side;
varying vec3 right;
varying vec3 towards;

void vertex() {
	ivec2 c = ivec2(round((MODEL_MATRIX[3].xz + g_zero) / cell)) + ivec2(INSTANCE_ID % 32, INSTANCE_ID / 32);
	int n = 1664 >> rank;
	ivec2 q = c;
	bool out_ = c.x < 0 || c.y < 0 || c.x >= n || c.y >= n;
	if (out_) {                                     // beyond the land stands a piece of its own wood, again and again, where the map has wood
		int m = 128 >> rank;
		q = (c % m + m) % m + (ivec2(1280, 768) >> rank);
	}
	vec4 v = round(texelFetch(trees, q, 0) * 255.0);
	vec2 p = (vec2(c) + (v.rg + 0.5) / 256.0) * cell;
	float tall = v.b / 6.0;
	int w = int(v.a);
	float luck = float(w & 15) / 16.0;
	float kind = float((w >> 4) & 3);
	float d = distance(p - g_zero, g_eye.xz);
	float j = (luck - 0.5);
	much = smoothstep(RING_IN, RING_OUT, d + j * 12.0) * (1.0 - smoothstep(ends * 0.82, ends, d * (1.0 + j * 0.24))) * g_trees;
	if (out_) {
		vec2 cv = cover_far(p);
		if (cv.y < 0.25 + 0.5 * fract(luck * 7.7) || cv.x > 0.3) much = 0.0;
	}
	if (v.b == 0.0 || (w >> 6) != rank || much <= 0.0) {
		VERTEX = vec3(0.0);
	} else {
		vec2 to = normalize(g_eye.xz - (p - g_zero));
		towards = vec3(to.x, 0.0, to.y);
		right = vec3(to.y, 0.0, -to.x);
		side = (atan(to.x, to.y) / TAU - luck) * 8.0;
		float broad = tall * 0.39 * (0.88 + 0.24 * fract(luck * 9.888));
		float h = height_of(p) - 0.15 - drop(p - g_zero - g_eye.xz);
		at = vec3(p.x - g_zero.x, h + (UV.y * -1.04 + 1.02) * tall, p.y - g_zero.y) + right * (UV.x * 2.0 - 1.0) * broad;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
		tree = vec3(luck, roof_of(p, 0.0).g, kind);
	}
	on = UV;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (much < 1.0 && dotted(FRAGCOORD.xy, much, false)) discard;
	float s = side + (dotted(FRAGCOORD.yx + vec2(17.0, 5.0), fract(side), true) ? 1.0 : 0.0);
	vec2 uv = (vec2(mod(floor(s), 8.0), floor(tree.z + 0.5)) + clamp(on, 0.008, 0.992)) / vec2(8.0, 3.0);
	float lod = clamp(log2(max(length(dFdx(on) * vec2(192.0, 256.0)), length(dFdy(on) * vec2(192.0, 256.0)))) - 0.3, 0.0, 4.0);
	vec4 v = textureLod(sheet, uv, lod);
	if (v.a < mix(0.5, 0.32, lod / 4.0)) discard;
	vec2 m = (v.rg * 255.0 - 128.0) / 127.0;
	vec3 n = normalize(right * m.x + vec3(0.0, m.y, 0.0) + towards * sqrt(max(0.0, 1.0 - dot(m, m))));
	float low = tree.y * (1.0 - smoothstep(0.35, 0.75, 1.02 - on.y * 1.04));
	vec3 col = vec3(tree_tone(tree.z, tree.x));
	vec4 f = haze(at);
	EMISSION = mix(col * tree_sky(n, v.b, low), f.rgb, f.a);
	ALBEDO = col * tree_sun(v.b, low) * (1.0 - f.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += g_sun_col * clamp(dot(NORMAL, LIGHT) * 0.85 + 0.15, 0.0, 1.0);
}
