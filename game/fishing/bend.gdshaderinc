// A fish that lives: it curls like a leaf and it swims. At curl 0 and swim 0 every mesh stays exactly as it was made.
// Long side along z, back up. A hood on its front uses the same with `along` = where the hood's zero is on the fish.
uniform float curl = 0.0;                                     // radians per metre, to the left or to the right
uniform float swim = 0.0;                                     // metres the tail swings out
uniform float beat = 0.0;                                     // where in its swing it is, radians
uniform float along = 0.0;
uniform float body_long = 0.42;

vec3 alive(vec3 v, inout vec3 n) {
	float z = v.z + along;
	float a = curl * z;
	float back = clamp(z / body_long + 0.5, 0.0, 1.0);
	float grow = back * back;
	float side = swim * grow * sin(beat - back * 4.2);
	a += swim * grow * cos(beat - back * 4.2) * -4.2 / body_long * 0.6;
	float c = abs(curl) < 0.001 ? 0.001 : curl;
	vec3 mid = vec3((1.0 - cos(c * z)) / c + side, 0.0, sin(c * z) / c);
	float ca = cos(a);
	float sa = sin(a);
	n = vec3(n.x * ca + n.z * sa, n.y, n.z * ca - n.x * sa);
	vec3 p = mid + vec3(v.x * ca, v.y, -v.x * sa);
	p.z -= along;
	return p;
}
