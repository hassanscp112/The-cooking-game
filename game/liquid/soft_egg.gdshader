// An egg in the soup: white that is like glass at first and closes to a soft cloud, and the yolk under a thin veil of it
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://pan/egg.gdshaderinc"
#include "res://liquid/wet.gdshaderinc"
uniform float done = 0.0;                // 0 raw, 1 as it should be, 2 like rubber
uniform vec3 soup : source_color = vec3(0.7, 0.5, 0.2);
uniform float spread = 1.0;
uniform float seed = 0.0;
uniform vec3 warmth = vec3(0.40, 0.235, 0.12);
varying vec2 p;
varying vec3 at;
varying vec3 up;

void vertex() {
	float firm = smoothstep(0.1, 0.9, done);
	VERTEX.xz *= mix(0.55, mix(1.14, 1.0, firm), spread);
	float y = VERTEX.y;
	VERTEX.y = y * mix(1.35, mix(0.72, 1.0, firm), spread);
	VERTEX.y += 0.0012 * (1.0 - firm) * sin(TIME * 3.0 + VERTEX.x * 160.0 + seed) * UV.x;
	p = VERTEX.xz + seed * 0.37;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float grain = egg_noise(p * 340.0);
	float set_ = smoothstep(0.05, 0.55, done);
	// what has not set is glass: you see the soup between
	float solid = set_ * 1.3 + (1.0 - UV.x) * 0.75 + (egg_noise(p * 150.0) - 0.5) * 0.7;
	float yolk_ = 1.0 - smoothstep(0.86, 1.04, UV.y + (grain - 0.5) * 0.10);
	float veil = smoothstep(0.35, 1.3, done);
	vec3 white = mix(vec3(0.66, 0.60, 0.43), vec3(0.88, 0.84, 0.74), set_);
	white *= 0.90 + 0.14 * egg_noise(p * 95.0);
	white = mix(soup * 0.72, white, clamp(smoothstep(0.1, 1.0, solid) + 0.10, 0.0, 1.0));
	white = mix(white, vec3(0.74, 0.67, 0.52), smoothstep(1.3, 2.0, done) * 0.7);
	vec3 gold = mix(vec3(0.93, 0.53, 0.035), vec3(0.90, 0.66, 0.22), smoothstep(0.8, 1.7, done));
	gold = mix(gold, white, veil * (0.22 + 0.62 * smoothstep(0.42, 0.75, egg_noise(p * 120.0 + 5.0) + UV.y * 0.25)));      // the veil has gaps
	vec3 c = mix(white, gold, yolk_ * UV2.x);
	vec4 m = mirror(normalize(up), normalize(CAMERA_POSITION_WORLD - at), 1.0);
	float shine = 1.0 - 0.5 * smoothstep(0.8, 1.8, done);
	ALBEDO = c;
	SPECULAR = 0.45 * shine;
	ROUGHNESS = 0.35;
	EMISSION = vec3(1.0, 0.84, 0.60) * (m.x * 0.30 + m.y * m.y * 0.05) * shine;
	IRRADIANCE = vec4(warmth, 1.0);
}
