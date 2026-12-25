// What flies over the manqal, always turned to the eye: 0 a spark, 0.5 a drop of fat, 1 a lump of charcoal.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
varying flat vec3 me;

void vertex() {
	me = INSTANCE_CUSTOM.xyz;
	vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float size = length(MODEL_MATRIX[0].xyz);
	v.xy += VERTEX.xy * size * vec2(1.0, me.x > 0.25 && me.x < 0.75 ? 1.7 : 1.0);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (me.x < 0.25) {
		ALBEDO = mix(vec3(1.0, 0.74, 0.26), vec3(0.85, 0.14, 0.02), me.y);
	} else if (me.x < 0.75) {
		ALBEDO = mix(vec3(0.62, 0.36, 0.13), vec3(1.0, 0.86, 0.55), step(length(p - vec2(-0.3, -0.3)), 0.4));
		ALPHA = step(length(p), 1.0);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	} else {
		ALBEDO = vec3(0.045, 0.040, 0.042) * (1.0 + 1.6 * step(p.y, -0.2 + 0.5 * p.x));
		ALPHA = step(abs(p.x) * 0.9 + abs(p.y) * (0.6 + 0.5 * me.z), 1.0);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
}
