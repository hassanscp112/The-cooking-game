// How a mixed filling looks: its grains take the colours of what it is made of, raw and done, and the tomato in it.
// state: r rice done, g meat done, b overdone, a sauce
uniform sampler2D grains : filter_nearest, repeat_enable;
uniform vec4 share = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec3 col0 : source_color = vec3(0.8, 0.735, 0.6);
uniform vec3 col1 : source_color = vec3(0.56, 0.17, 0.12);
uniform vec3 col2 : source_color = vec3(0.2, 0.36, 0.09);
uniform vec3 col3 : source_color = vec3(0.83, 0.76, 0.64);
uniform vec3 end0 : source_color = vec3(0.90, 0.865, 0.775);          // and done
uniform vec3 end1 : source_color = vec3(0.40, 0.245, 0.15);
uniform vec3 end2 : source_color = vec3(0.18, 0.24, 0.07);
uniform vec3 end3 : source_color = vec3(0.76, 0.62, 0.37);
uniform vec2 dye = vec2(0.0);

vec3 stuffed(vec2 uv, vec4 state) {
	vec3 g = texture(grains, uv).rgb;
	vec3 c = g.g < share.r ? mix(col0, end0, state.r) : g.g < share.r + share.g ? mix(col1, end1, state.g) : g.g < share.r + share.g + share.b ? mix(col2, end2, state.g) : mix(col3, end3, state.g);
	float own = fract(g.g * 31.7);
	c *= mix(0.35, 1.12, g.r);
	c = mix(c, c * vec3(1.02, 0.66, 0.10), clamp(dye.x * (0.55 + 0.9 * own), 0.0, 1.0));
	vec3 red = mix(c * vec3(0.66, 0.20, 0.085) + vec3(0.045, 0.0, 0.0), c * vec3(0.80, 0.36, 0.13) + vec3(0.02, 0.004, 0.0), state.r);      // tomato gets darker and more orange in the pot
	c = mix(c, red, clamp(dye.y * (0.7 + 0.6 * own), 0.0, 1.0));
	return c;
}
