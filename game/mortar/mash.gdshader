// Powder, crumbs, paste: the top of what lies in a vessel. Its height is a small picture, its colour another one.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
uniform sampler2D tall : filter_linear, repeat_disable;       // how high, how thick, how thick the pool on it, millimetres
uniform sampler2D tint : source_color, filter_linear, repeat_disable;
uniform sampler2D skins : filter_nearest_mipmap, repeat_disable;
uniform float reach = 0.1;
uniform float across = 27.0;
uniform float wall[16];
uniform vec2 heights = vec2(0.0, 0.1);
uniform float wet = 0.0;
uniform float runny = 0.0;
uniform float coarse = 0.0;
uniform float greasy = 0.0;
uniform float speck = 0.0;
uniform float strings = 0.0;                                 // soft long strings in it, burnt aubergine
uniform vec3 film : source_color = vec3(0.7, 0.5, 0.1);       // what lies on top of it, oil or lemon juice
uniform float veil = 0.5;                                    // and how much it hides
uniform float clear_ = 0.0;                                  // 1: nothing but oil on a pale plate. One sees the plate through it
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying mat3 turn;
varying vec2 on;
varying float low;
varying float wallside;                                      // here it runs into the wall
uniform float top_of_it = 9.0;                                // a sauce in a deep bowl stands nowhere higher than this
varying float tall_up;
varying float gone;                                          // and here is only wall

// how high its top is, and how thick it is there with what stands on it
vec2 lies(vec2 uv) {
	vec3 q = texture(tall, uv).rgb * 0.001;
	return vec2(q.r, q.g + q.b * 2.0);
}

float high(vec2 i) {
	return texture(tall, (i + 0.5) / across).r * 0.001;
}

void vertex() {
	vec2 i = UV;
	vec2 own = lies((i + 0.5) / across);
	float y = own.r;
	float step_ = 2.0 * reach / (across - 1.0);
	float l = high(i - vec2(1.0, 0.0));
	float r = high(i + vec2(1.0, 0.0));
	float u = high(i - vec2(0.0, 1.0));
	float d = high(i + vec2(0.0, 1.0));
	NORMAL = normalize(vec3(l - r, 1.5 * step_, u - d));
	low = clamp(((l + r + u + d) * 0.25 - y) / step_ * 2.2, -0.5, 1.0);
	// Beside a wall it goes on level, right into the stone, and that is its edge. On an open floor it gets thin and ends, see below
	wallside = 0.0;
	gone = 0.0;
	float least = mix(0.0005, 0.0018, wet);                           // what is thinner is no layer, only a smear
	if (own.g < least) {
		vec3 sum = vec3(0.0);
		for (int k = 0; k < 9; k++) {
			vec2 q = lies((i + vec2(float(k % 3), float(k / 3)) - 0.5) / across);
			sum += vec3(q.r, 1.0, q.g) * step(least, q.g);
		}
		float level = sum.x / max(sum.y, 1.0);
		if (sum.y > 0.5 && level < y - 0.0010) {
			y = level;
			wallside = smoothstep(1.0, 1.8, sum.z / sum.y / least);
		} else {
			y += 0.0007 * smoothstep(0.1, 1.0, own.g / least);
			gone = step(0.5, wet) * step(sum.y, 0.5) * step(0.36 * step_, length(vec2(l - r, u - d)));
		}
	} else {
		vec2 what = texture(tall, (i + 0.5) / across).gb;
		float flat_ = smoothstep(0.5, 0.95, what.y / max(what.x + what.y, 0.01));      // a sauce lies level by itself, the wall beside it must not pull it up
		y = mix(y, (l + r + u + d) * 0.25, 0.42 * wet * (1.0 - flat_)) + 0.0007;     // no corners in something soft, or the ink draws them
	}
	vec2 p = VERTEX.xz * reach;
	float k = clamp((y - heights.x) / (heights.y - heights.x), 0.0, 1.0) * 15.0;
	int a = int(min(k, 14.0));
	float w = mix(wall[a], wall[a + 1], k - float(a)) + 0.0035;      // never through the wall
	float far = length(p);
	if (far > w && (own.r - own.g > y + 0.002 || heights.y - heights.x > 0.05)) {      // on a flat floor nothing is in its way, however low it lies. A bowl has a wall all round
		p *= w / far;
	}
	VERTEX = vec3(p.x, y, p.y);
	on = p / reach;
	tall_up = y;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	turn = mat3(MODEL_MATRIX);
}

float skin(vec2 p, vec2 tile) {
	return texture(skins, (tile + clamp(fract(p), 0.02, 0.98)) * vec2(0.25, 0.5)).r;
}

void fragment() {
	// four looks around the place: round edges and soft slopes, however coarse the net is
	vec2 uv = (on * 0.5 + 0.5) * ((across - 1.0) / across) + 0.5 / across;
	float e = 0.62 / across;
	vec3 a = texture(tall, uv + vec2(-e, -e)).rgb;
	vec3 b = texture(tall, uv + vec2(e, -e)).rgb;
	vec3 c1 = texture(tall, uv + vec2(-e, e)).rgb;
	vec3 d = texture(tall, uv + vec2(e, e)).rgb;
	vec3 all = (a + b + c1 + d) * 0.00025;
	float thick = all.g;
	float pool = all.b;
	vec3 slope = vec3((a.r + c1.r) - (b.r + d.r), 0.0, (a.r + b.r) - (c1.r + d.r)) * 0.0005;
	slope.y = 1.24 / across * 2.0 * reach * 0.80;
	vec2 p = on * reach / 0.075;
	float crumbs = skin(p, vec2(2.0, 1.0));
	float even = mix(0.12 + 0.88 * skin(p * 1.4, vec2(1.0, 1.0)), skin(p, vec2(3.0, 1.0)), wet);
	float g = mix(even, crumbs, coarse * 0.85);
	if (strings > 0.0) {                                         // bundles of them, each its own way, one over the other
		float one = 0.0;
		float top = 0.0;
		for (int k = 0; k < 4; k++) {
			float f = float(k);
			vec2 q = p + 0.10 * sin(p.yx * vec2(7.3 - f, 6.1 + f) + f * 2.4);
			float way = f * 0.9 + 0.7 * sin(p.x * 3.1 + f * 1.9) + 0.6 * cos(p.y * 2.6 - f);
			vec2 u = vec2(q.x * cos(way) + q.y * sin(way), q.y * cos(way) - q.x * sin(way));
			float here = sin(u.x * 8.0 + f * 1.7) * sin(u.y * 3.7 + f * 2.9 + 1.3 * sin(u.x * 3.0)) + 0.25 * even;
			float s = skin(vec2(u.x * 1.15 + 0.06 * sin(u.y * 17.0), 0.5 + 0.2 * f), vec2(2.0, 0.0));
			if (here > top) {
				one = mix(one * 0.75, s, smoothstep(top, top + 0.30, here));
				top = here;
			}
		}
		g = mix(g, 0.30 + 0.62 * one + 0.18 * even, strings);
	}
	float some = thick + pool * 2.0;
	float w0 = 2.6 / across;                                      // pushed thin between thick places, it is still a film
	float around_ = max(min(lies(uv + vec2(w0, w0 * 0.4)).y, lies(uv - vec2(w0, w0 * 0.4)).y), min(lies(uv + vec2(-w0 * 0.4, w0)).y, lies(uv + vec2(w0 * 0.4, -w0)).y));
	float least = mix(0.00015, 0.0013, wet * (1.0 - 0.6 * runny)) + mix(0.0011, 0.0003, wet) * (1.0 - crumbs);
	float bare = (1.0 - smoothstep(0.0001, 0.0006, thick)) * step(0.00003, pool);      // only a sauce, nothing under it but the plate: its edge is round, and as full of colour as its middle
	least = mix(least, 0.0007, bare);
	if (gone > 0.02 || tall_up > top_of_it || some < mix(0.00015, 0.0009, wet) || some < least * (1.0 - smoothstep(0.0, 0.35, wallside)) * (1.0 - 0.95 * wet * smoothstep(0.0016, 0.0032, around_))) {      // thin places are only a scattering
		discard;
	}
	float calm = wet * (1.0 - 0.75 * max(coarse * (1.0 - strings), 0.8 * strings));                    // a smooth paste is one colour, its shape is what one looks at
	vec3 c = texture(tint, on * 0.5 + 0.5).rgb * mix(mix(0.30 + 0.80 * g, 0.74 + 0.26 * g, calm), 0.88, 0.75 * smoothstep(0.0002, 0.0020, pool));      // oil lies still and smooth on it
	float w = 2.6 / across;                                      // what stands around it takes its light away
	vec2 f1 = texture(tall, uv + vec2(w, w * 0.4)).rg;
	vec2 f2 = texture(tall, uv + vec2(-w * 0.4, w)).rg;
	vec2 f3 = texture(tall, uv - vec2(w, w * 0.4)).rg;
	vec2 f4 = texture(tall, uv + vec2(w * 0.4, -w)).rg;
	vec4 up = vec4(f1.r, f2.r, f3.r, f4.r) - (a.r + b.r + c1.r + d.r) * 0.25;
	up = mix(min(up, vec4(0.0)), up, smoothstep(vec4(0.5), vec4(2.0), vec4(f1.g, f2.g, f3.g, f4.g)));       // the bare wall doesn't count
	float deep_ = dot(up, vec4(0.25)) * 0.001 / (w * 2.0 * reach);
	c *= clamp(1.0 - 1.15 * deep_ - 0.25 * low, 0.52, 1.20);    // hollows are darker, ridges lighter
	c *= 1.0 - speck * step(skin(p * 1.7 + 0.37, vec2(1.0, 1.0)), 0.77);
	c = mix(c, mix(vec3(0.62, 0.52, 0.38), vec3(0.84, 0.74, 0.56), clear_), bare);
	float o = max(smoothstep(0.0002, 0.0009, pool), bare);       // the edge of a pool, and what is below it shows through
	vec3 deep = film * mix(1.0, 0.62, smoothstep(0.001, 0.009, pool));
	vec3 seen = c * pow(min(film * 1.12, vec3(1.0)), vec3(mix(0.45 + pool * 130.0, 0.10 + pool * 60.0, clear_ * bare)));          // the deeper, the more gold
	c = mix(c, mix(seen, deep, clamp(veil * (0.25 + pool * 110.0), 0.0, 0.92)), o);
	vec3 dx = dFdx(at);
	vec3 dy = dFdy(at);
	vec3 n = normalize(turn * normalize(slope));
	float bump = (0.0016 * mix(coarse, 0.9, strings) + 0.0004) * g * (1.0 - o);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
	n = normalize(abs(det) * n - clamp(grad, vec3(-abs(det) * 0.7), vec3(abs(det) * 0.7)));
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float shine = mix(wet * (0.35 + 0.65 * max(runny, greasy)) * (1.0 - 0.6 * coarse * (1.0 - strings)), 1.0, o);
	vec4 m = mirror(n, v, shine);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c * (1.0 - 0.16 * wet);
	EMISSION = vec3(1.0, 0.72, 0.42) * (m.x * mix(mix(0.10, 0.42, runny) * smoothstep(0.80, 0.97, g), 0.75, o) + m.y * 0.09 + m.z * 0.05);
}
