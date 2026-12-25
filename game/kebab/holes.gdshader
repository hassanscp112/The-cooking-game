// The air holes low down in the manqal's sides: black while it is cold, and at night one sees by them where the coals glow.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D state : filter_linear, repeat_disable;         // see coals.gdshader

void fragment() {
	vec4 now = textureLod(state, UV2, 0.0);
	float edge = smoothstep(0.50, 0.30, distance(UV, vec2(0.5)));
	float h = now.r * smoothstep(0.05, 0.4, now.b) * (0.92 + 0.08 * sin(TIME * 2.1 + UV2.x * 60.0)) * (0.55 + 0.45 * edge);
	ALBEDO = vec3(0.012, 0.010, 0.010);
	EMISSION = mix(vec3(0.30, 0.018, 0.004) * smoothstep(0.10, 0.30, h), vec3(0.95, 0.24, 0.02), smoothstep(0.28, 0.62, h));
}
