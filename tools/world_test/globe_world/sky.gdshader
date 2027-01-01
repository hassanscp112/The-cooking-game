shader_type sky;
// The same sky the far land fades into. On a bent world the edge of the sea lies lower than straight ahead, the more the higher one stands: under it there is only haze.
uniform vec3 sun_way = vec3(0.4, 0.5, 0.3);
uniform vec3 near_sky = vec3(0.74, 0.77, 0.76);
uniform vec3 top_sky = vec3(0.30, 0.46, 0.62);
uniform vec3 by_sun = vec3(0.98, 0.84, 0.62);
uniform float dips = 0.0;                                       // how far the edge lies under straight ahead, as a slope
uniform sampler2D puffs : filter_linear_mipmap, repeat_enable;
#include "res://look/as_written.gdshaderinc"

void sky() {
	vec3 way = normalize(EYEDIR);
	float up = max(way.y, 0.0);
	float s = max(dot(way, normalize(sun_way)), 0.0);
	vec3 c = mix(near_sky, top_sky, 1.0 - exp(-up * 4.5));
	c = c + (by_sun - c) * (0.42 * pow(s, 5.0) * exp(-up * 3.0) + 0.25 * pow(s, 40.0));
	if (way.y > 0.01) {                                        // clouds on a bent layer 900 m up: they sink behind the edge too
		float R = 47746.0;
		float t = -R * way.y + sqrt(R * R * way.y * way.y + 2.0 * R * 900.0);
		vec2 q = way.xz * t / 9000.0;
		float n = textureLod(puffs, q, 2.0).g + 0.5 * textureLod(puffs, q * 3.1, 2.0).g;
		float k = smoothstep(0.12, 0.45, n) * (1.0 - smoothstep(7000.0, 9300.0, t));
		c = mix(c, mix(vec3(0.93, 0.92, 0.89), vec3(0.66, 0.69, 0.72), smoothstep(0.25, 0.7, n)), k * 0.8);
	}
	c = mix(c, vec3(1.0, 0.96, 0.84), smoothstep(0.99965, 0.9998, s) * step(0.0, way.y));
	COLOR = as_written(c);
}
