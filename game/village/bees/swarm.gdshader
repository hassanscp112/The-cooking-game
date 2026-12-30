// Bees: where one is follows from the time alone. The columns of its transform are no turn and size: they are its hive, and the ways to its two flowers.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../../look/evening.gdshaderinc"
uniform float size = 1.35;
uniform float still = -1.0;                  // for pictures: the time stands here
uniform vec3 house = vec3(0.0, -99.0, 0.0);    // the middle of its floor: they fly round it, not through it
varying vec3 at;

// a way through the air: up a little, a bow to the side, and never quite steady
vec3 way(vec3 a, vec3 b, float t, vec3 own, float s) {
	float e = t * t * (3.0 - 2.0 * t);
	vec3 p = mix(a, b, e);
	float arch = 4.0 * e * (1.0 - e);
	float l = length(b - a);
	p.y += arch * (0.35 + 0.16 * l * own.y);
	p.xz += vec2(-(b - a).z, (b - a).x) * arch * own.x * 0.30;
	p += vec3(sin(s * 5.1 + own.z * 9.0), 0.7 * sin(s * 6.7 + own.x * 7.0), sin(s * 4.3 + own.y * 8.0)) * 0.055 * arch;
	return p;
}

void vertex() {
	vec3 hive = MODEL_MATRIX[3].xyz;
	vec3 own = vec3(INSTANCE_CUSTOM.b * 2.0 - 1.0, INSTANCE_CUSTOM.a, INSTANCE_CUSTOM.r);
	float s = (still < 0.0 ? TIME : still);
	float lap = 21.0 / INSTANCE_CUSTOM.g;
	float k = fract(s / lap + INSTANCE_CUSTOM.r) * 7.0;      // out, sit, over to the next, sit, home, inside
	float round_ = floor(s / lap + INSTANCE_CUSTOM.r);
	vec3 f = hive + MODEL_MATRIX[0].xyz, g = hive + MODEL_MATRIX[1].xyz;
	vec3 p, q;
	float sits = 0.0, there = 1.0;
	if (k < 1.3) { p = way(hive, f, k / 1.3, own, s); q = way(hive, f, min(k / 1.3 + 0.02, 1.0), own, s + 0.05); }
	else if (k < 2.6) { p = f; q = f + vec3(cos(own.z * 40.0 + round_ + floor(k * 5.0)), 0.0, sin(own.z * 40.0 + round_ + floor(k * 5.0))) * 0.1; sits = 1.0; }
	else if (k < 3.6) { p = way(f, g, (k - 2.6), own, s); q = way(f, g, min(k - 2.58, 1.0), own, s + 0.05); }
	else if (k < 4.8) { p = g; q = g + vec3(cos(own.z * 30.0 + floor(k * 4.0)), 0.0, sin(own.z * 30.0 + floor(k * 4.0))) * 0.1; sits = 1.0; }
	else if (k < 6.2) { p = way(g, hive, (k - 4.8) / 1.4, own.zyx, s); q = way(g, hive, min((k - 4.8) / 1.4 + 0.02, 1.0), own.zyx, s + 0.05); }
	else { p = hive; q = hive + vec3(0.0, 0.0, 1.0); there = 0.0; }
	for (int i = 0; i < 2; i++) {
		vec3 d = ((i == 0 ? p : q) - house - vec3(0.0, 1.0, 0.0)) / vec3(4.55, 5.7, 4.55);
		float l = length(d);
		vec3 o = l < 1.0 ? (d / max(l, 0.01) - d) * vec3(4.55, 5.7, 4.55) : vec3(0.0);
		if (i == 0) p += o; else q += o;
	}
	// nobody is stung: they swing round whoever stands there
	for (int i = 0; i < people_n; i++) {
		vec3 d = p - people[i].xyz;
		float r = length(d.xz);
		float near = (1.0 - smoothstep(0.35, 1.05, r)) * step(d.y, people[i].w + 0.5) * (1.0 - sits * 0.6);
		vec2 off = r > 0.01 ? d.xz / r : vec2(1.0, 0.0);
		vec2 push = off * near * 0.75 + vec2(-off.y, off.x) * near * 0.35 * sign(own.x);
		p.xz += push; q.xz += push;
		p.y += near * 0.35; q.y += near * 0.35;
	}
	vec3 z = q - p;
	z = length(z) > 0.0005 ? normalize(z) : vec3(0.0, 0.0, 1.0);
	z.y *= 0.5;
	z = normalize(z);
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	vec3 y = cross(z, x);
	vec3 v = VERTEX;
	if (COLOR.b > 0.5) {
		float beat = sits > 0.5 ? 0.12 * sin(s * 3.0 + own.z * 20.0) + 0.5 : sin(s * 71.0 + own.z * 20.0);
		v.y += abs(v.x) * beat * 0.9;
	}
	float asleep = 1.0 - smoothstep(0.06, 0.16, dot(sun_light, vec3(0.33)) + 0.35 * dot(sky_up, vec3(0.33)));      // in the dark they are at home
	at = p + (x * v.x + y * v.y + z * v.z) * size * there * (1.0 - asleep);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	vec3 col = COLOR.b > 0.5 ? vec3(0.62, 0.60, 0.54) : mix(vec3(0.70, 0.40, 0.07), vec3(0.055, 0.038, 0.025), step(0.5, COLOR.g));
	vec3 l = sky_up * 0.85 + sky_down * 0.25 + sun_light * 0.5;
	ALBEDO = col * COLOR.r * l;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
