// The light on the trees of the great world that is not the sun's: the sky over the crowns and what comes back from the ground. Whoever owns the hour fills it in.
// The sun is a real lamp with real shade. COLOR.r of every shape says how much sky it sees through the leaves round it (tools/art/great/trees/wood.py, Shade).
uniform vec3 sky_up = vec3(0.30, 0.36, 0.34);
uniform vec3 sky_down = vec3(0.075, 0.062, 0.040);
uniform vec3 through_leaves = vec3(0.060, 0.072, 0.022);     // what is left of it deep in a crown: little, and green
uniform vec3 sun_in = vec3(0.0);                            // the sun's own light, for the glow of leaves that other leaves stand over
uniform float clock = 0.0;                                    // seconds
uniform vec3 wind = vec3(0.77, -0.64, 0.5);                    // which way (x, z), and how strong: 0 still, 0.5 a usual day, 1 a storm

vec3 from_sky(vec3 face, float sees) {
	return mix(sky_down, sky_up, clamp(face.y * 0.5 + 0.5, 0.0, 1.0)) * sees + through_leaves * (1.0 - sees);
}

/// how far a place of a tree is blown. foot: where the tree stands, v: from there, in metres, bough: 0 at the trunk, 1 at the ends, leaf: 0 wood, up to 1 at the tip of a spray
vec3 blown(vec3 foot, vec3 v, float bough, float leaf) {
	float gust = 0.45 + 0.55 * sin(clock * 0.31 + dot(foot.xz + v.xz, wind.xy) * -0.045) * sin(clock * 0.17 + foot.x * 0.11);
	gust = wind.z * (0.35 + max(gust, 0.0));
	float own = dot(foot.xz, vec2(0.37, 0.71));
	float h = max(v.y, 0.0) / 30.0;
	float trunk = h * h * (0.10 * gust + 0.035 * wind.z * sin(clock * 0.9 + own));      // trunks hardly move
	float a = clock * 1.55 + own + v.x * 0.45 + v.y * 0.31;
	float b = clock * 1.21 + own * 1.7 + v.z * 0.52 - v.y * 0.23;
	vec3 o = vec3(wind.x, 0.0, wind.y) * (trunk + bough * gust * (0.07 + 0.05 * sin(a)));
	o.y += bough * gust * 0.075 * sin(b);
	float t = clock * 6.3 + dot(v, vec3(5.1, 3.7, 4.3));
	o += leaf * gust * vec3(0.012 * sin(t), 0.030 * sin(t * 1.31 + 1.0), 0.012 * cos(t * 0.87));
	return o;
}
