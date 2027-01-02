// What all paints of the trees share: which shape of it is there (great/trees/level.gdshaderinc) and how the wind moves it (as in great/trees/air.gdshaderinc).
#include "light.gdshaderinc"
#include "res://great/trees/level.gdshaderinc"

vec3 blown(vec3 foot, vec3 v, float bough, float leaf) {
	float t = wood_wet.w;
	float strong = wood_wet.z;
	const vec2 WAY = vec2(0.77, -0.64);
	float gust = 0.45 + 0.55 * sin(t * 0.31 + dot(foot.xz + v.xz, WAY) * -0.045) * sin(t * 0.17 + foot.x * 0.11);
	gust = strong * (0.35 + max(gust, 0.0));
	float own = dot(foot.xz, vec2(0.37, 0.71));
	float h = max(v.y, 0.0) / 30.0;
	float trunk = h * h * (0.10 * gust + 0.035 * strong * sin(t * 0.9 + own));
	vec3 o = vec3(WAY.x, 0.0, WAY.y) * (trunk + bough * gust * (0.07 + 0.05 * sin(t * 1.55 + own + v.x * 0.45 + v.y * 0.31)));
	o.y += bough * gust * 0.075 * sin(t * 1.21 + own * 1.7 + v.z * 0.52 - v.y * 0.23);
	float f = t * 6.3 + dot(v, vec3(5.1, 3.7, 4.3));
	return o + leaf * gust * vec3(0.012 * sin(f), 0.030 * sin(f * 1.31 + 1.0), 0.012 * cos(f * 0.87));
}
