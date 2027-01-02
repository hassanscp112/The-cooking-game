// Scrambled egg: yellow and white run through each other, wet while it is soft, brown where it lay on the iron
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://cooking/browning.gdshaderinc"
uniform float seed = 0.0;
uniform float yellow = 0.7;
uniform float done = 0.3;
uniform vec3 to = vec3(0.0);
uniform vec3 from = vec3(0.0);
uniform vec3 tone : source_color = vec3(0.93, 0.82, 0.60);      // what was mixed into it, and how much of its colour comes from that
uniform float plain = 0.0;
uniform vec3 warmth = vec3(0.46, 0.33, 0.17);
varying vec3 p;
varying vec3 n;

float lump(vec3 q) {
	return sin(q.x + 2.0 * sin(q.z * 0.7 + seed)) * sin(q.z + 1.7 * sin(q.y + seed * 1.3)) * 0.5 + 0.5;
}

void vertex() {
	p = VERTEX;
	n = NORMAL;
	VERTEX *= 1.0 - 0.12 * clamp(done - 1.0, 0.0, 1.0);
}

void fragment() {
	float a = lump(p * 210.0 + seed);
	float grain = fract(sin(dot(floor(p * 420.0), vec3(12.99, 78.23, 37.72))) * 43758.55);
	vec3 gold = mix(vec3(0.82, 0.64, 0.26), vec3(0.88, 0.74, 0.40), grain * 0.35 + a * 0.5);
	vec3 white = vec3(0.90, 0.86, 0.74);
	vec3 c = mix(white, gold, smoothstep(0.92 - yellow, 1.12 - yellow, a * 0.6 + 0.30));
	c = mix(c, tone * (0.84 + 0.10 * a + 0.05 * grain), plain);
	c = mix(c * vec3(1.02, 0.94, 0.80), c, smoothstep(0.2, 0.9, done));
	c = mix(c, c * vec3(0.93, 0.88, 0.72), clamp(done - 1.0, 0.0, 1.0));
	vec3 q = normalize(n);
	float b = dot(q * q, mix(from, to, step(vec3(0.0), q)));
	c = browned(c, b * mix(0.6 + 0.7 * a, 0.82 + 0.28 * a, plain), mix(grain, 0.5 + 0.25 * (grain - 0.5), plain));      // dough gets an even gold
	float wet = 1.0 - smoothstep(0.3, 1.1, done);
	c *= 0.86 + 0.18 * smoothstep(0.1, 0.7, lump(p * 430.0 - seed));                 // little hollows
	ALBEDO = c;
	SPECULAR = 0.12 + 0.20 * wet;
	ROUGHNESS = mix(0.7, 0.42, wet);
	IRRADIANCE = vec4(warmth, 1.0);
}
