// What stir.gd works out: water that something has touched. Everything asks for it by still water's places.
uniform sampler2D stir : filter_linear, repeat_disable, hint_default_black;
uniform vec4 stir_at = vec4(0.0);                             // its corner (x, z), 1 / how wide it is, 1: there is one

/// how high the water stands there over the big waves, and how much foam lies on it
vec2 stirred(vec2 p) {
	vec2 q = (p - stir_at.xy) * stir_at.z;
	if (stir_at.w < 0.5 || min(q.x, q.y) < 0.004 || max(q.x, q.y) > 0.996) {
		return vec2(0.0);
	}
	return textureLod(stir, q, 0.0).rb;
}

/// how it leans
vec2 stirred_lean(vec2 p) {
	if (stir_at.w < 0.5) {
		return vec2(0.0);
	}
	float e = 0.25;
	return vec2(stirred(p + vec2(e, 0.0)).x - stirred(p - vec2(e, 0.0)).x, stirred(p + vec2(0.0, e)).x - stirred(p - vec2(0.0, e)).x) / (2.0 * e);
}
