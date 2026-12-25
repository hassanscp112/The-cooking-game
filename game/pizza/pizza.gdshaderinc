// What dough, cheese and everything that lies on a pizza have to agree on: where it has risen, how far it is baked, how high the sauce
// and the molten cheese stand, and the light of the oven.
#include "res://cooking/browning.gdshaderinc"
uniform sampler2D cover : filter_linear, repeat_disable;             // seen from above. r sauce, g cheese as it lies once it has run, b what lies on it, a how much of the cheese is mozzarella
uniform sampler2D state : filter_linear, repeat_enable;              // round the pizza (x) and outwards (y): r brown / 1.25, g how far the cheese is, b how far the dough has risen
uniform sampler2D grain : filter_nearest_mipmap, repeat_enable;      // r dough, g crust, b tomato, a cheese
uniform sampler2D spots : filter_linear_mipmap, repeat_enable;       // r wide clouds, g blisters, b fine clouds, a lace
uniform float burns = 0.0;                                           // the fire beside it, 0 when it is out of the oven
uniform vec3 blaze = vec3(0.0);                                      // in the world
const float MOST = 10.0;                                             // millimetres that a full 1.0 in `cover` stands for

vec4 baked_at(vec2 polar) {
	return textureLod(state, vec2(polar.x, clamp(polar.y, 0.09, 0.91)), 0.0);
}

// millimetres of molten cheese. Thin cheese tears into lace, and it climbs up a little at what stands in it
float cheese_on(vec2 uv, vec4 c, float melt) {
	float run = smoothstep(0.10, 0.62, melt);
	float lace = textureLod(spots, uv * 3.1, 0.0).a;
	float edge = c.b * (1.0 - c.b) * 4.0;
	return max(0.0, c.g * MOST * run * (1.0 + 0.9 * edge) - 0.22 - 0.55 * (1.0 - lace) * run);
}

float stands(vec2 uv, float melt) {
	vec4 c = textureLod(cover, uv, 0.0);
	return c.r * MOST * (1.0 - 0.45 * melt) + cheese_on(uv, c, melt);
}

vec3 oven_light(vec3 at, vec3 face, float t) {
	vec3 to = blaze - at;
	float d2 = dot(to, to);
	float nl = clamp(dot(face, normalize(to + vec3(0.0, 0.06, 0.0))) * 0.75 + 0.25, 0.0, 1.0);
	float flick = 0.90 + 0.07 * sin(t * 7.0) + 0.05 * sin(t * 17.0);
	return vec3(1.0, 0.60, 0.30) * burns * flick * (nl * 0.17 / (0.045 + d2) + 0.32);
}

// the fire mirrored in what is wet
float oven_glint(vec3 at, vec3 face, vec3 eye) {
	return pow(clamp(dot(face, normalize(normalize(blaze + vec3(0.0, 0.05, 0.0) - at) + normalize(eye - at))), 0.0, 1.0), 36.0) * burns;
}
