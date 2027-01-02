// The light, the sky and the weather belong to great/air/.
#include "res://great/air/light.gdshaderinc"

#ifndef BEFORE_EYE
#define BEFORE_EYE
/// leaves and twigs right before the eye go dot by dot, or one spray fills the whole picture
bool before_eye(vec2 at_dot, vec3 at_, vec3 eye) {
	return noise_dot(at_dot + 31.0) >= smoothstep(0.55, 1.40, distance(at_, eye));
}
#endif

#ifndef FLOOR_LIGHT
#define FLOOR_LIGHT
uniform sampler2D trail : filter_nearest, repeat_enable, hint_default_black;      // what has been trodden round the eye, 48 m: how much, when, which way (floor.gd, tread)

/// how far the grass still lies here because somebody went, and which way. It gets up again in some minutes
vec4 trodden(vec2 xz, vec3 eye) {
	vec4 t = textureLod(trail, xz / 48.0, 0.0);
	return vec4(t.r * (1.0 - smoothstep(25.0, 200.0, wood_wet.w - t.g)) * smoothstep(23.5, 21.0, length(xz - eye.xz)), 0.0, t.ba);
}

/// where a meadow is more straw than green, 0 to 1. The ground and every blade on it ask the same, so a patch keeps its colour from near to far
float gold_at(vec2 xz) {
	return smoothstep(0.30, 0.70, textureLod(gaps, xz * 0.029 + 0.13, 2.0).g * 0.62 + textureLod(gaps, xz * 0.113 + 0.57, 2.0).g * 0.38);
}

/// gusts that go over high grass: it lies down before them and shows its paler side
float waves_at(vec2 xz) {
	float g = gust_at(xz);
	return g * (0.55 + 0.9 * textureLod(gaps, (xz - wood_gust.xy * wood_wet.w * 2.2) * 0.060, 1.5).g);
}
#endif
