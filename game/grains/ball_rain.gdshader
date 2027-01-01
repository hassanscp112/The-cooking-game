// Chickpeas in the air, one by one. The whole flight is worked out here, as in rain.gdshader: each only knows where, when and how fast it started.
// The columns of its place hold: x how fast it goes, y (when it started, seconds until it lands, a number of its own), z (how long it stays lying; less than 0: it falls
// into something wet, bobs once and sinks so many metres, size, 0)
shader_type spatial;
render_mode cull_back, specular_disabled, skip_vertex_transform, depth_draw_always, shadows_disabled;
uniform float now = 0.0;
#include "res://grains/ball_look.gdshaderinc"

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 k = MODEL_MATRIX[1].xyz;
	vec3 z = MODEL_MATRIX[2].xyz;
	float t = now - k.x;
	float fly = clamp(t, 0.0, k.y);
	vec3 p = from + v * fly + vec3(0.0, -4.9 * fly * fly, 0.0);
	float s = z.y * step(0.0, t);
	float after = t - k.y;
	float turned = fly;
	if (after > 0.0) {
		vec2 way = normalize(vec2(cos(k.z * 40.0), sin(k.z * 40.0)) * 0.8 + normalize(v.xz + vec2(0.001)));
		if (z.x < 0.0) {                                       // under it goes, up again, and slowly down
			float dive = -0.020 * sin(min(after, 0.24) * 13.0) * (1.0 - smoothstep(0.1, 0.24, after));
			float sinks = max(after - 0.24 - 0.9 * fract(k.z * 7.7), 0.0);
			p.y += dive * min(1.0, -z.x / 0.022) - min(0.05 * sinks, -z.x) - 0.002;
			p.xz += way * min(0.022, -z.x) * (1.0 - exp(-after * 3.0));
			turned += 0.25 * (1.0 - exp(-after * 3.0));
			s *= 1.0 - smoothstep(0.30, 0.45, sinks);
		} else {                                               // it hops, hops lower, and rolls out
			float a = 0.15 + 0.07 * k.z;
			float b = a * 0.55;
			float h = after < a ? after * (a - after) : after < a + b ? (after - a) * (a + b - after) : 0.0;
			p.y += 4.9 * h + 0.005;
			float far = (0.10 + 0.24 * fract(k.z * 3.7)) * (1.0 - exp(-after * 2.6)) / 2.6;
			p.xz += way * far;
			turned += far * 12.0;
			s *= 1.0 - smoothstep(z.x, z.x + 0.15, after);
		}
	}
	float a1 = k.z * 90.0 + turned * mix(-11.0, 11.0, fract(k.z * 3.7));
	float b1 = k.z * 50.0 + turned * 9.0;
	mat3 m = mat3(vec3(cos(a1), 0.0, sin(a1)), vec3(0.0, 1.0, 0.0), vec3(-sin(a1), 0.0, cos(a1))) * mat3(vec3(cos(b1), sin(b1), 0.0), vec3(-sin(b1), cos(b1), 0.0), vec3(0.0, 0.0, 1.0));
	ball = VERTEX;
	own = COLOR.rgb;
	at = p + m * VERTEX * s;
	n_ = m * NORMAL;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n_, 0.0)).xyz);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	ALBEDO = peel(v);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n_), 0.0)).xyz);
	ALPHA = 1.0;
}
