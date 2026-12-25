// Minced meat round an iron. Its shape is a small picture: one row of dots for every ring along the iron, one dot for every direction round it.
// So squeezing it only changes a few numbers, and the phone's graphics chip builds the shape.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

#include "mince.gdshaderinc"
#include "../cooking/browning.gdshaderinc"
uniform sampler2D shape : filter_nearest, repeat_disable;       // r: from the middle, metres. g: how far the ring hangs down
uniform sampler2D skin : filter_linear, repeat_enable;          // r: browning / 1.25, g: wet, b: fat on it, a: done / 2; fewer dots than the shape
uniform sampler2D relief : filter_linear, repeat_enable;        // how high its strands lie, for the light
uniform float start = 0.05;              // where the first ring is
uniform float gap = 0.0053;               // from ring to ring
uniform float grain = 0.140;              // one repeat of the crumbs, metres
uniform int rings = 66;
uniform int spokes = 12;
uniform vec3 down = vec3(0.0, -1.0, 0.0);                       // in the skewer's own space
uniform vec2 bitten = vec2(-9.0, 9.0);    // only what lies between these is left, metres from the grip: the rest has been eaten
uniform float lit = 0.0;                  // what you aim at catches light
uniform vec4 dust = vec4(0.0);           // strewn over it: its colour, a: how thick it lies on whatever looks up
uniform vec3 warmth = vec3(0.40, 0.205, 0.085);

varying vec2 at;
varying float deep_;                     // 0 on a ridge .. 1 in the dent a finger left
varying float inside;                    // 1 where one looks into it: a bite

vec3 place(int i, int k) {
	k = (k + spokes) % spokes;
	i = clamp(i, 0, rings - 1);
	vec4 s = texelFetch(shape, ivec2(i, k), 0);
	float a = 6.2831853 * float(k) / float(spokes);
	vec2 way = normalize(vec2(cos(a) * 1.8, sin(a)));               // WIDE in meat.gd
	float along = start + gap * float(i);
	float gone = max(along - bitten.y, bitten.x - along);
	if (gone > gap) s.r = 0.0;                                      // the rest of the net closes the end
	else if (gone > 0.0) s.r *= 0.90 + 0.10 * sin(a * 3.0 + (bitten.x + bitten.y) * 900.0);      // teeth leave no straight line
	return vec3(way * s.r, -clamp(along, bitten.x, bitten.y + 0.0025 * sin(a * 2.0 + bitten.y * 700.0))) + down * s.g;
}

void vertex() {
	int i = int(UV.x + 0.5);
	int k = int(UV.y + 0.5);
	VERTEX = place(i, k);
	vec3 along = place(i + 1, k) - place(i - 1, k);
	vec3 round_ = place(i, k + 1) - place(i, k - 1);
	vec3 n = cross(along, round_);
	float a = 6.2831853 * float(k) / float(spokes);
	NORMAL = dot(n, n) > 1e-14 ? normalize(n) : vec3(cos(a), sin(a), 0.0);
	float here = texelFetch(shape, ivec2(clamp(i, 0, rings - 1), k % spokes), 0).r;
	float round_about = 0.0;
	for (int n = -3; n <= 3; n++) round_about += texelFetch(shape, ivec2(clamp(i + n, 0, rings - 1), k % spokes), 0).r / 7.0;
	deep_ = 1.0 - smoothstep(-0.0024, 0.0016, here - round_about);
	inside = smoothstep(0.2, 1.0, max(start + gap * float(i) - bitten.y, bitten.x - start - gap * float(i)) / gap);
	at = vec2(UV.x / float(rings - 1), UV.y / float(spokes));
}

void fragment() {
	vec2 g = vec2(at.x * gap * float(rings - 1) / grain, at.y);
	vec3 raw;
	vec3 done;
	float high;
	mince(g, 0.5 + 0.5 * sin(at.x * 23.0) * sin(at.y * 12.566 + at.x * 9.0), raw, done, high);
	vec4 s = texture(skin, vec2(clamp(at.x, 0.024, 0.976), at.y + 0.0625));
	float brown = s.r * 1.25;
	float cooked = clamp((1.0 - s.g) * 1.3, 0.0, 1.0);
	brown = max(0.0, brown + (0.12 - 0.30 * deep_) * smoothstep(0.05, 0.5, brown));      // the ridges first
	float dry = smoothstep(0.62, 0.95, s.a) * (1.0 - s.b);
	done = mix(done, vec3(dot(done, vec3(0.34))) * vec3(1.05, 0.92, 0.80), dry * 0.7);         // left too long it gets grey
	vec3 c = browned(done, brown, mix(0.5, high, 0.8));
	c *= 1.0 + 0.55 * smoothstep(0.20, 0.45, brown) * (1.0 - smoothstep(0.70, 0.95, brown));       // fat on it catches the light of the coals
	c = mix(raw, c, smoothstep(0.0, 1.0, cooked));
	c = mix(c, mix(raw, done * vec3(0.92, 0.80, 0.68), smoothstep(0.30, 0.42, s.a)), smoothstep(0.35, 0.65, inside));
	float there = 0.0;
	if (dust.a > 0.0) {
		vec2 crumb = floor(g * vec2(1.0, 0.45) * 90.0);
		float one = fract(sin(dot(crumb, vec2(12.989, 78.233))) * 43758.55);
		float patch_ = 0.75 + 0.5 * sin(at.x * 41.0 + 1.7 * sin(at.y * 12.566)) * sin(at.y * 18.85 + at.x * 13.0);      // nobody strews evenly
		float much = 0.50 * (1.0 - exp(-2.2 * dust.a)) * patch_;           // however much: the brown meat still looks through
		there = step(one * 0.8 + 0.25 * high, much * smoothstep(-0.45, 0.55, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y));
		c = mix(c, dust.rgb * (0.50 + 0.6 * fract(one * 7.7)), there * 0.85);
	}
	ALBEDO = c * mix(1.14, 0.70, deep_);
	float shine = (1.0 - there) * max(glaze(brown, 0.0), max(s.b, 0.35 * (1.0 - cooked)));
	SPECULAR = 0.55 * shine * smoothstep(0.35, 0.80, high);          // it glistens crumb by crumb, it is not glazed
	ROUGHNESS = mix(0.46, 0.34, s.b * cooked);
	// the strands catch the light one by one
	float e = 1.0 / 128.0;
	float hx = textureLod(relief, g + vec2(e, 0.0), 0.0).r - textureLod(relief, g - vec2(e, 0.0), 0.0).r;
	float hy = textureLod(relief, g + vec2(0.0, e), 0.0).r - textureLod(relief, g - vec2(0.0, e), 0.0).r;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz * hx * mix(1.0, 0.8, worked) - vec3(0.0, 1.0, 0.0) * hy * mix(0.7, 0.55, worked));
	IRRADIANCE = vec4(warmth, 1.0);
	EMISSION = (c * vec3(1.0, 0.88, 0.70) + 0.03) * 0.34 * lit;
}
