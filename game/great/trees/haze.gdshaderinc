// The air between the eye and the tree
uniform vec3 air = vec3(0.34, 0.37, 0.33);
uniform vec3 air_glow = vec3(0.10, 0.07, 0.03);
uniform vec3 sun_to = vec3(0.3, 0.8, 0.5);
uniform float far = 260.0;                                    // metres until most is haze

vec4 hazy(vec3 at_, vec3 eye) {
	vec3 to = at_ - eye;
	float d = length(to);
	return vec4(air + air_glow * pow(max(dot(to / d, sun_to), 0.0), 4.0), 1.0 - exp(-pow(d / far, 1.25)));
}
