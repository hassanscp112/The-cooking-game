// The light, the sky and the weather belong to great/air/.
#include "res://great/air/light.gdshaderinc"

#ifndef BEFORE_EYE
#define BEFORE_EYE
/// leaves and twigs right before the eye go dot by dot, or one spray fills the whole picture
bool before_eye(vec2 at_dot, vec3 at_, vec3 eye) {
	return noise_dot(at_dot + 31.0) >= smoothstep(0.55, 1.40, distance(at_, eye));
}
#endif
