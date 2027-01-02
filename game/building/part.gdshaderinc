// What all parts of a house have in common: when they come in, how the forest's light falls on them, how weather and the wet ground get at them.
// UV2.x: when this part came (seconds of the house's own clock), UV2.y: its turn in the building order. COLOR.r: how free it lies to the sky.
#include "res://great/floor/light.gdshaderinc"
uniform float clock = 1e6;                                     // the house's own time
uniform float done = 1e6;                                      // so far the work has come: what has a later turn isn't there yet
uniform mat4 stands = mat4(1.0);                               // where the house stands, from its own measures into the world
varying vec3 at;
varying vec3 side;
varying float gate;
varying float turn;

/// a part that comes settles down the last hand's breadth, and then it lies
float settles(float came, float order) {
	float a = clamp((clock - came) / 0.28, 0.0, 1.0);
	float b = clamp((done - order) / 3.0, 0.0, 1.0);
	float k = 1.0 - min(a, b);
	return k * k * 0.07;
}

/// a picture of bumps laid on a face, whatever way the picture runs
vec3 bumpy(vec3 v, vec3 dx, vec3 dy, vec2 ux, vec2 uy, vec2 n, float deep) {
	vec3 t = dx * uy.y - dy * ux.y;
	vec3 b = dy * ux.x - dx * uy.x;
	float l = max(dot(t, t), dot(b, b));
	float s = sign(ux.x * uy.y - ux.y * uy.x);
	return l < 1e-14 ? v : normalize(v + (t * n.x - b * n.y) * s * inversesqrt(l) * deep);
}

/// the sky's light: from above, from below, and little of it under a roof
vec3 by_day(vec3 v, mat4 from_view, float free) {
	vec3 f = mat3(from_view) * v;
	return free * from_sky(f, sky_at(at) * (0.5 + 0.5 * free));
}

/// wet earth splashes up, and green creeps after it, more where the sun never comes
vec4 foot_of(vec3 face, float rough) {
	float up = at.y - bed_at(at.xz).r;
	float splash = smoothstep(0.55, 0.0, up + (rough - 0.5) * 0.35);
	float shady = 0.5 - 0.5 * face.z;
	float green = smoothstep(0.62, 0.95, splash * 0.75 + shady * 0.28 + (rough - 0.5) * 0.9);
	return vec4(splash, green, up, shady);
}
