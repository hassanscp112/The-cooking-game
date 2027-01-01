// What dough, cheese and everything that lies on a pizza have to agree on: where it has risen, how far it is baked, how high the sauce
// and the molten cheese stand, and the light of the oven.
#include "res://cooking/browning.gdshaderinc"
#include "res://oven/firelight.gdshaderinc"
uniform sampler2D cover : filter_linear, repeat_disable;             // seen from above. r sauce, g cheese as it lies once it has run, b what lies on it, a how much of the cheese is mozzarella
uniform sampler2D state : filter_linear, repeat_enable;              // round the pizza (x) and outwards (y): r brown / 1.25, g how far the cheese is, b how far the dough has risen
uniform sampler2D grain : filter_nearest_mipmap, repeat_enable;      // r dough, g crust, b tomato, a cheese
uniform sampler2D spots : filter_linear_mipmap, repeat_enable;       // r wide clouds, g blisters, b fine clouds, a lace
uniform bool frozen = false;                                         // a knife has gone through it: every corner is where it stays, see piece.gd
uniform vec3 slit_from = vec3(0.0);                                  // in the world: a cut that is being made, from here
uniform vec3 slit_to = vec3(0.0);
uniform vec3 mark_from = vec3(0.0);                                  // and where the next one would go
uniform vec3 mark_to = vec3(0.0);
const float EDGE = 0.027;                                            // so wide is the rim, Pizza.EDGE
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

float along_line(vec3 at, vec3 from, vec3 to) {
	vec2 ab = to.xz - from.xz;
	float l2 = dot(ab, ab);
	return l2 < 0.00001 ? 1.0 : distance(at.xz, from.xz + ab * clamp(dot(at.xz - from.xz, ab) / l2, 0.0, 1.0));
}

// where the knife has gone already it is dark, and a fine light line shows where it would go: a dot or two of the picture wide, near or far
vec3 knifed(vec3 c, vec3 at) {
	float d = along_line(at, slit_from, slit_to);
	c *= 1.0 - 0.82 * (1.0 - smoothstep(0.0012, 0.0026, d));
	float m = along_line(at, mark_from, mark_to);
	float line = 1.0 - smoothstep(0.75, 1.35, m / max(length(vec2(dFdx(m), dFdy(m))) * 1.4142, 0.0002));
	return mix(c, vec3(1.0, 0.90, 0.68), line * 0.8 * step(0.003, d) * step(m, 0.01));
}

// What is wet or fat mirrors the bright gap between the trees. It is painted, not lit: so it is as bright as the hour lets everything be
float mirrors(vec3 at, vec3 face, vec3 eye, float tight) {
	vec3 h = normalize(normalize(eye - at) + vec3(0.36, 0.84, -0.41));
	return pow(clamp(dot(face, h), 0.0, 1.0), tight);
}
