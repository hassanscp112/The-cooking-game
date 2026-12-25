// Powder, crumbs, paste: the top of what lies in a vessel. Its height is a small picture, its colour another one.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
uniform sampler2D tall : filter_nearest, repeat_disable;
uniform sampler2D tint : source_color, filter_linear, repeat_disable;
uniform sampler2D skins : filter_nearest_mipmap, repeat_disable;
uniform float reach = 0.1;
uniform float wall[16];
uniform vec2 heights = vec2(0.0, 0.1);
uniform float wet = 0.0;
uniform float runny = 0.0;
uniform float coarse = 0.0;
uniform float greasy = 0.0;
uniform float speck = 0.0;
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying vec2 on;
varying float thick;
varying float low;

float high(ivec2 i, float mid) {
	float y = texelFetch(tall, clamp(i, ivec2(0), ivec2(26)), 0).r;
	return y < -0.5 ? mid : y;
}

void vertex() {
	ivec2 i = ivec2(UV + 0.5);
	float y = high(i, heights.x);
	float step_ = 2.0 * reach / 26.0;
	float l = high(i - ivec2(1, 0), y);
	float r = high(i + ivec2(1, 0), y);
	float u = high(i - ivec2(0, 1), y);
	float d = high(i + ivec2(0, 1), y);
	NORMAL = normalize(vec3(l - r, 1.5 * step_, u - d));
	low = clamp(((l + r + u + d) * 0.25 - y) / step_ * 2.2, -0.5, 1.0);
	vec2 p = VERTEX.xz * reach;
	float k = clamp((y - heights.x) / (heights.y - heights.x), 0.0, 1.0) * 15.0;
	int a = int(min(k, 14.0));
	float w = mix(wall[a], wall[a + 1], k - float(a)) + 0.0012;      // never through the wall
	float far = length(p);
	if (far > w) {
		p *= w / far;
	}
	VERTEX = vec3(p.x, y, p.y);
	on = p / reach;
	thick = texelFetch(tall, clamp(i, ivec2(0), ivec2(26)), 0).g;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float skin(vec2 p, vec2 tile) {
	return texture(skins, (tile + clamp(fract(p), 0.02, 0.98)) * vec2(0.25, 0.5)).r;
}

void fragment() {
	vec2 p = on * reach / 0.075;
	float crumbs = skin(p, vec2(2.0, 1.0));
	float even = mix(0.12 + 0.88 * skin(p * 1.4, vec2(1.0, 1.0)), skin(p, vec2(3.0, 1.0)), wet);
	float g = mix(even, crumbs, coarse * 0.85);
	if (thick < 0.00015 + mix(0.0011, 0.0006, wet) * (1.0 - crumbs)) {      // thin places are only a scattering
		discard;
	}
	vec3 c = texture(tint, on * 0.5 + 0.5).rgb * (0.30 + 0.80 * g);
	c *= 1.0 - 0.45 * low;                                     // hollows are darker, ridges lighter
	c *= 1.0 - speck * step(skin(p * 1.7 + 0.37, vec2(1.0, 1.0)), 0.77);
	vec3 dx = dFdx(at);
	vec3 dy = dFdy(at);
	vec3 n = normalize(n_);
	float bump = (0.0016 * coarse + 0.0004) * g;
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
	n = normalize(abs(det) * n - clamp(grad, vec3(-abs(det) * 0.7), vec3(abs(det) * 0.7)));
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float shine = wet * (0.35 + 0.65 * max(runny, greasy)) * (1.0 - 0.6 * coarse);
	vec4 m = mirror(n, v, shine);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c * (1.0 - 0.16 * wet);
	EMISSION = vec3(1.0, 0.72, 0.42) * (m.x * mix(0.10, 0.42, runny) * smoothstep(0.80, 0.97, g) + m.y * 0.09 + m.z * 0.05);
}
