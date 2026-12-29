// The wind that goes over the farm meadow in waves. Whatever bends in it asks here, so one gust runs through wheat, grass and flowers alike.
uniform vec4 breeze = vec4(0.86, 0.50, 0.6, 0.0);            // which way it goes (x, z), how strong, how far it has gone in metres
uniform sampler2D gusts : filter_linear, repeat_enable;

/// how hard it blows here just now, 0 to 1
float gust(vec2 p) {
	vec2 q = vec2(dot(p, breeze.xy) - breeze.w, dot(p, vec2(-breeze.y, breeze.x)) * 0.55);
	float big = textureLod(gusts, q * 0.0052, 0.0).r;
	float small = textureLod(gusts, q * 0.021 + 0.3, 0.0).r;
	return smoothstep(0.36, 0.66, big * 0.62 + small * 0.38);
}
