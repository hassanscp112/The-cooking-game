// Dust in the great hall when a low sun shines through its woven ends. Drawn only while one stands inside.
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/marsh/hall.gdshaderinc"
const int STEPS = 11;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ax = hall.zw;
	vec2 side = vec2(-ax.y, ax.x);
	vec3 mid = vec3(hall.x, hall_is.w, hall.y);
	vec3 a = (CAMERA_POSITION_WORLD - land_at) - mid;
	vec3 b = at - mid;
	vec3 p = vec3(dot(a.xz, ax), a.y, dot(a.xz, side));
	vec3 to = vec3(dot(b.xz, ax), b.y, dot(b.xz, side)) - p;
	vec3 sun = vec3(dot(sun_to.xz, ax), sun_to.y, dot(sun_to.xz, side));
	float much = 0.0;
	float jump = rnd(FRAGCOORD.xy);
	for (int i = 0; i < STEPS; i++) {
		float f = (float(i) + jump) / float(STEPS);
		vec3 q = p + to * f * f;
		if (arched(q.z, q.y) < 1.0 && q.y > 0.0) {
			float t = (sign(sun.x) * hall_is.x - q.x) / sun.x;
			vec2 there = vec2(q.z + sun.z * t, q.y + sun.y * t);
			float dust = textureLod(drifting, vec2(q.x * 0.045 + TIME * 0.006, q.y * 0.11 + q.z * 0.07 - TIME * 0.004), 0.0).r;
			much += woven_end(there.x, there.y, smoothstep(8.0, 34.0, t)) * step(there.y, hall_is.z) * smoothstep(0.30, 0.66, dust) * f * exp(-t * 0.045);
		}
	}
	much *= length(to) / float(STEPS) * 2.0;
	vec3 look = normalize(at - (CAMERA_POSITION_WORLD - land_at));
	float ahead = 0.35 + 0.65 * pow(max(dot(look, sun_to), 0.0), 2.0);
	ALBEDO = sun_light * floor(much * 0.17 * ahead * 24.0 + 0.5) / 24.0 * smoothstep(0.50, 0.25, sun_to.y);
}
