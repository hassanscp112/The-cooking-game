// Which of its shapes a tree shows. Two levels share the dots between them: where one goes, the other one comes, never both and never none.
#include "res://great/planet.gdshaderinc"
uniform vec4 reach = vec4(-2.0, -1.0, 1.0e6, 1.1e6);           // metres on the ground: comes from x to y, goes from z to w
varying flat vec4 level_;                                       // how much of it has come, how much is not gone yet, and where in the order of dots this tree begins

/// in vertex(): level_ = level_of(foot, INSTANCE_CUSTOM, eye)
vec4 level_of(vec3 foot, vec4 own, vec3 eye) {
	float d = distance(foot.xz, eye.xz);
	return vec4(smoothstep(reach.x, reach.y, d), 1.0 - smoothstep(reach.z, reach.w, d), floor(own.xy * 64.0));
}

bool elsewhere(vec2 at_dot, vec4 l) {
	vec2 q = at_dot + l.zw;
	return (l.y < 1.0 && !dotted(q, l.y, true)) || (l.x < 1.0 && !dotted(q, 1.0 - l.x, false));
}
