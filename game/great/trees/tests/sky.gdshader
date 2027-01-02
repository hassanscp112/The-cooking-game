shader_type sky;
// Only for looking at single trees: a sky, and under it the far wood as a dim jagged band
uniform vec3 air = vec3(0.4);
uniform vec3 air_glow = vec3(0.1);
uniform vec3 sun_to = vec3(0.3, 0.8, 0.5);
uniform vec3 top = vec3(0.3, 0.4, 0.5);

float n1(float x) {
	float i = floor(x);
	return mix(fract(sin(i * 12.9898) * 43758.5453), fract(sin((i + 1.0) * 12.9898) * 43758.5453), smoothstep(0.0, 1.0, x - i));
}

void sky() {
	vec3 w = normalize(EYEDIR);
	vec3 c = mix(air, top, 1.0 - exp(-max(w.y, 0.0) * 3.2));
	vec3 glow = air_glow * pow(max(dot(w, sun_to), 0.0), 4.0);
	c += glow * exp(-max(w.y, 0.0) * 1.5);
	float a = atan(w.x, w.z) * 40.0;
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float rim = 0.135 - 0.030 * k + 0.030 * n1(a * (0.5 + 0.3 * k) + k * 31.0) + 0.016 * n1(a * 2.7 + k * 17.0) + 0.006 * n1(a * 11.0);
		c = mix(c, (air + glow) * mix(0.95, 0.74 - 0.13 * k, smoothstep(-0.005, 0.07, w.y)), step(w.y, rim));
	}
	COLOR = c;
}
