shader_type sky;
#include "res://grey.gdshaderinc"

void sky() {
	vec3 way = normalize(EYEDIR);
	vec3 c = sky_way(normalize(vec3(way.x, max(way.y, 0.02), way.z)));
	if (way.y > 0.01) {                             // clouds on a bent layer 1100 m up: they sink behind the edge too
		float R = 47746.0;
		float t = -R * way.y + sqrt(R * R * way.y * way.y + 2.0 * R * 1100.0);
		vec2 q = way.xz * t / 9000.0 + vec2(TIME * 0.0004, 0.0);
		float n = textureLod(g_puffs, q, 0.6 + log2(t / 1800.0)).r + 0.45 * textureLod(g_puffs, q * 3.3, 2.0 + log2(t / 1800.0)).g;
		float k = smoothstep(0.76, 1.02, n) * (1.0 - smoothstep(7000.0, 9800.0, t));
		c = mix(c, mix(g_near_sky, g_by_sun, 0.35) * mix(1.06, 0.84, smoothstep(0.85, 1.15, n)), k * 0.7);
	}
	float s = dot(way, g_sun);
	c = mix(c, min(g_by_sun * 1.12, vec3(1.0)), smoothstep(0.99955, 0.9998, s));
	COLOR = c;
}
