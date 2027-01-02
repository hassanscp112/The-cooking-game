// What the trees are made of: the same for the whole ones and for the pictures that are taken of them
uniform bool leaves = false;
uniform sampler2D plants : filter_nearest_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform bool is_fern = false;                                     // a fern

vec4 stuff(vec2 uv, float luck) {
	if (leaves) {
		vec4 c = texture(plants, uv);
		return vec4(c.rgb * tint, c.a);
	}
	float n = texture(grain, uv * vec2(0.35, 0.05) + luck).g + 0.6 * texture(grain, uv * vec2(0.9, 0.22) + luck).g;
	return vec4(tint * (1.0 + 0.7 * n), 1.0);
}

/// in there one's eyes get used to the dark: up is how high over the foot of the tree
float shady(float up) {
	return is_fern ? 1.0 : mix(1.15, 1.0, smoothstep(5.0, 17.0, up));
}
