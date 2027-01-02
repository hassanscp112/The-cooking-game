// An egg that was opened on a pizza, once a knife has gone through it: plain corners with its colours, see Egg.solid().
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
#include "res://cooking/browning.gdshaderinc"
varying vec3 at;

float speck(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9, 78.2)), dot(i + vec2(1, 0), vec2(12.9, 78.2)), dot(i + vec2(0, 1), vec2(12.9, 78.2)), dot(i + vec2(1, 1), vec2(12.9, 78.2)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float fine = speck(at.xz * 620.0);
	vec3 white = vec3(0.87, 0.85, 0.78) * (0.90 + 0.10 * speck(at.xz * 190.0));
	vec3 yolk = mix(vec3(0.90, 0.42, 0.03), vec3(0.86, 0.58, 0.17), 0.35 + 0.3 * fine);
	vec3 c = browned(mix(white, yolk, smoothstep(0.35, 0.65, UV.x)), UV.y * (0.6 + 0.8 * fine), fine);
	ALBEDO = c;
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
}
