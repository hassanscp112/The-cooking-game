// The white of an egg as long as it is raw: nearly glass, with an edge that stands up and one lantern in it. It clouds before it sets, and then it
// looks like what has set (egg_white_at), so that nobody sees where the one begins and the other ends.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://pan/egg.gdshaderinc"
#include "res://liquid/wet.gdshaderinc"
uniform vec3 below : source_color = vec3(0.20, 0.14, 0.09);
uniform vec3 tone : source_color = vec3(0.93, 0.82, 0.60);
uniform float plain = 0.0;
uniform vec3 warmth = vec3(0.56, 0.43, 0.30);
varying vec2 p;
varying vec3 at;

void vertex() {
	VERTEX = egg_top(UV.x, UV.y) + vec3(0.0, 0.0002, 0.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
	p = VERTEX.xz;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 r = egg_ray(atan(p.y, p.x) / TAU + 1.0);
	float q = length(p) / max(r.x, 0.001);
	float done = egg_set(q, r, p) + beaten * 0.35;
	if (done >= 0.52) {
		discard;
	}
	vec3 n = egg_slope(p, 1.0, 0.0) + vec3(egg_noise(p * 70.0 + TIME * 0.3) - 0.5, 0.0, egg_noise(p * 70.0 + 5.0 - TIME * 0.3) - 0.5) * 0.14;
	n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec4 m = mirror(n, normalize(CAMERA_POSITION_WORLD - at), 1.0);
	float rim = smoothstep(0.84, 0.97, q);
	float cloud = smoothstep(0.08, 0.50, done);
	vec4 w = egg_white_at(p, q, max(0.0008, egg_high(p, q, r, 0.0, 1.0)), 0.5, below);
	float yellow = egg_mixed(p);
	vec3 c = mix(mix(vec3(0.62, 0.58, 0.40), w.rgb, cloud), mix(vec3(0.84, 0.57, 0.18), tone * 0.92, plain), yellow);
	ALBEDO = c;
	EMISSION = vec3(1.0, 0.88, 0.68) * (m.x * 0.42 + m.y * m.y * 0.05 + (rim * 0.05 + m.z * 0.04) * (1.0 - cloud));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	SPECULAR = 0.45;
	ROUGHNESS = 0.24;
	IRRADIANCE = vec4(warmth, 1.0);
	ALPHA = clamp(0.10 + 0.10 * egg_thick(p) + 0.22 * rim * (1.0 - cloud) + 0.90 * cloud * cloud + m.x * 0.6 + yellow * mix(0.8, 1.0, plain), 0.0, 1.0);
}
