// The light round the bread oven, for the oven itself and for the straw over it: the day like everywhere, and the fire that looks out of its mouth.
#include "res://look/evening.gdshaderinc"
uniform float lamp_power = 0.0;                        // how dark it is: 1 at night
uniform float awake = 0.0;                             // 1 when somebody stands before the mouth: the draught makes it glow
uniform vec3 mouth = vec3(0.0, 1.22, 1.30);            // in the oven's own frame: where the fire's light comes from, a little inside
const vec3 EMBER = vec3(1.0, 0.52, 0.22);
const vec3 BEFORE = vec3(0.0, 1.00, 2.75);             // the lit ground and air before the mouth throw some of it back

float flicker() {
	return 0.90 + 0.06 * sin(TIME * 6.3) + 0.05 * sin(TIME * 14.7 + 2.0 * sin(TIME * 2.9)) + 0.03 * sin(TIME * 2.1) + 0.14 * awake;
}

/// the sun with a soft edge: the shade of the straw and the leaves falls on round things here, and one looks at them from close by
vec3 soft_sun(vec3 at, vec3 face) {
	vec3 a = normalize(cross(face, vec3(0.31, 0.90, 0.22))) * 0.10;
	vec3 b = cross(face, a);
	vec3 p = at + face * 0.05;
	float much = (sun_sees(p + a) + sun_sees(p - a * 0.5 + b * 0.86) + sun_sees(p - a * 0.5 - b * 0.86)) / 3.0;
	return sun_light * (clamp(dot(face, sun_to) * 0.92 + 0.08, 0.0, 1.0) * much);
}

/// what falls out of the mouth onto a place in the oven's own frame
vec3 from_mouth(vec3 p, vec3 n) {
	vec3 to = mouth - p;
	float d2 = dot(to, to);
	vec3 way = to / sqrt(d2 + 0.0001);
	float cone = smoothstep(-0.05, 0.75, -way.z);        // the walls of the mouth hold it together
	float nl = clamp(dot(n, way) * 0.8 + 0.2, 0.0, 1.0);
	float much = cone * nl * mix(0.28, 2.6, lamp_power) / (0.55 + d2 * 0.62);
	to = BEFORE - p;
	d2 = dot(to, to);
	nl = clamp(dot(n, to) / sqrt(d2 + 0.01) * 0.65 + 0.35, 0.0, 1.0);
	much += nl * smoothstep(0.6, 1.8, p.z + 0.35 * p.y) * mix(0.05, 0.62, lamp_power) / (0.6 + d2 * 0.34);
	return EMBER * (much * flicker());
}
