// The white of an egg as long as it is raw: nearly glass, with an edge that stands up and one lantern in it. It clouds before it sets.
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled, specular_disabled, fog_disabled;
#include "res://pan/egg.gdshaderinc"
#include "res://liquid/wet.gdshaderinc"
varying vec2 p;
varying float q;
varying float set_;
varying vec3 at;
varying vec3 up;

void vertex() {
	q = UV.x;
	vec4 r = egg_ray(UV.y);
	vec3 v = egg_top(q, UV.y);
	float dq = q > 0.9 ? -0.08 : 0.08;
	vec3 v2 = egg_top(max(q, 0.02), UV.y);
	vec3 n = normalize(cross(egg_top(max(q, 0.02), UV.y + 0.03125) - v2, (egg_top(max(q + dq, 0.02), UV.y) - v2) * sign(dq)));
	VERTEX = v + n * 0.0002;
	NORMAL = n;
	p = v.xz;
	set_ = r.y;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = (MODEL_MATRIX * vec4(n, 0.0)).xyz;
}

void fragment() {
	float done = egg_set(q, vec4(1.0, set_, 0.0, 0.0), p) + beaten * 0.35;
	if (done >= 0.52) {
		discard;
	}
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(up + vec3(egg_noise(p * 70.0 + TIME * 0.3) - 0.5, 0.0, egg_noise(p * 70.0 + 5.0 - TIME * 0.3) - 0.5) * 0.16);
	vec4 m = mirror(n, v, 1.0);
	float rim = smoothstep(0.80, 0.97, q);
	float cloud = smoothstep(0.10, 0.50, done);
	vec3 c = mix(vec3(0.62, 0.58, 0.40), vec3(0.74, 0.70, 0.60), cloud);
	float yellow = egg_mixed(p);
	c = mix(c, vec3(0.82, 0.54, 0.16), yellow);
	ALBEDO = c;
	EMISSION = vec3(1.0, 0.80, 0.55) * (m.x * 0.55 + m.y * m.y * 0.05 + rim * 0.05 + m.z * 0.04) + c * vec3(0.10, 0.075, 0.05);
	ALPHA = clamp(0.13 + 0.10 * egg_thick(p) + 0.22 * rim + 0.68 * cloud + m.x * 0.6 + yellow * 0.8, 0.0, 0.97);
}

void light() {
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(d * 0.7 + 0.3, 0.0, 1.0) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(max(dot(NORMAL, h), 0.0), 60.0) * 0.12;
}
