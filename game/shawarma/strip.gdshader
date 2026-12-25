// Shaved meat: many strips in one go. Each is a bent piece of the roll's outside: brown and crisp on its round side, juicy on its flat one, and the
// slices of the stack run across it. Zero is its middle, X runs along it, +Y is the crisp side.
// UV: x along 0..1, y across 0..1. UV2.x: 1 the crisp side, 0 the cut one.
// INSTANCE_CUSTOM: x how long, metres. y how far it is bent, radians. z how brown / 1.25. w its own number.
// COLOR of the instance: r how wide * 8, g share of chicken, b share of fat, a share that is raw.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

#include "flesh.gdshaderinc"
uniform float thick = 0.0085;            // one slice of the stack, metres
varying vec2 at;                         // metres along and across
varying float crisp;
varying float edge;
varying vec4 me;
varying vec4 of_;

void vertex() {
	me = INSTANCE_CUSTOM;
	of_ = COLOR;
	float long_ = me.x;
	float wide = COLOR.r / 8.0;
	float seed = me.w;
	float v = UV.y * 2.0 - 1.0;
	float u = UV.x - 0.5;
	float bend = me.y * (0.75 + 0.5 * seed);
	float a = bend * u;
	float round_ = long_ / max(abs(bend), 0.05) * sign(bend + 0.0001);
	vec2 mid = vec2(round_ * sin(a), round_ * (1.0 - cos(a)));
	vec2 up = vec2(-sin(a), cos(a));
	float ragged = 1.0 + 0.22 * sin(UV.x * 17.0 + seed * 40.0 + v * 2.0) + 0.12 * sin(UV.x * 31.0 + seed * 90.0);           // its sides are torn, not cut
	ragged *= mix(0.55, 1.0, smoothstep(0.0, 0.18, min(UV.x, 1.0 - UV.x)));
	float body = 0.0062 * sqrt(max(0.0, 1.0 - v * v * 0.94)) * mix(0.45, 1.0, smoothstep(0.0, 0.15, min(UV.x, 1.0 - UV.x)));
	float high = UV2.x > 0.5 ? body : -0.0012;
	float curl_ = (v * v) * wide * 0.30 * (0.4 + 0.6 * sin(UV.x * 5.0 + seed * 20.0));                             // and its edges roll up as they dry
	high += curl_ + 0.004 * sin(UV.x * 9.0 + seed * 60.0);
	float twist = (fract(seed * 7.7) - 0.5) * 1.1 * u;
	vec3 p = vec3(mid + up * high, v * wide * 0.5 * ragged);
	p.yz = mat2(vec2(cos(twist), sin(twist)), vec2(-sin(twist), cos(twist))) * p.yz;
	VERTEX = p;
	vec3 n = UV2.x > 0.5 ? vec3(up, v * 0.9) : vec3(-up, 0.0);
	n.yz = mat2(vec2(cos(twist), sin(twist)), vec2(-sin(twist), cos(twist))) * n.yz;
	NORMAL = normalize(n);
	at = vec2(UV.x * long_, v * wide * 0.5);
	crisp = UV2.x;
	edge = abs(v);
}

void fragment() {
	float seed = floor(me.w * 97.0);
	vec3 g = texture(flesh, vec2(at.x / 0.24 + me.w * 3.0, at.y / 0.24 + me.w * 7.0)).rgb;
	float s = at.x / thick + 0.6 * sin(at.y * 90.0 + me.w * 30.0) + 0.7 * (g.b - 0.5) + seed;
	float line = floor(s);
	float f = s - line;
	float own = some(line);
	float pick = some(floor(line / 3.0) + 51.0);
	float kind = pick < of_.b ? 2.0 : pick < of_.b + of_.g ? 1.0 : 0.0;
	vec3 raw;
	vec3 done;
	meat_of(kind, own, g, raw, done);
	float dome = 1.0 - pow(abs(f * 2.0 - 1.0), 3.0);
	float high = 0.55 * dome + 0.45 * g.r;
	float side = crisp > 0.5 ? 1.0 - 0.55 * smoothstep(0.55, 1.0, edge) : 0.0;
	float brown = me.z * 1.25 * side + (1.0 - side) * 0.10;
	brown += (high - 0.5) * 0.30 * smoothstep(0.05, 0.4, brown);
	vec3 c = browned(done, max(brown, 0.0), mix(0.5, g.r, 0.75));
	c *= 1.0 + 0.65 * smoothstep(0.20, 0.45, brown) * (1.0 - smoothstep(0.72, 0.98, brown));
	c = mix(c, raw, smoothstep(0.35, 0.65, of_.a * (1.0 - side) + 0.25 * (g.r - 0.5)));
	ALBEDO = c * mix(0.50, 1.08, smoothstep(0.10, 0.60, high));
	float shine = mix(0.75, glaze(brown, 0.0), side);
	SPECULAR = 0.55 * shine * smoothstep(0.35, 0.8, high);
	ROUGHNESS = mix(0.50, 0.32, shine);
	IRRADIANCE = vec4(warmth, 1.0);
}
