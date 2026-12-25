// What swims on top of a thick sauce: soft lumps of tomato, slivers of onion and green. A flat round lies on the liquid
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back, shadows_disabled;

uniform sampler2D pulp : filter_linear, repeat_enable;
uniform vec3 sauce : source_color = vec3(0.6, 0.2, 0.05);
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX.xz * vec2(1.0), 0.0, 0.0).xzyw).xz;
}

void fragment() {
	vec2 u = (floor(at * 900.0) + 0.5) / 900.0;
	float a = TIME * 0.03;
	u = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * u;
	vec4 p = texture(pulp, u * 11.0 + 0.31);
	if (p.a < 0.67 + 0.02 * sin(TIME * 0.7 + u.x * 60.0)) {
		discard;
	}
	vec3 c = sauce * (0.55 + 1.0 * p.r) * vec3(1.1, 0.85, 0.75);
	c = mix(c, vec3(0.80, 0.38, 0.13) * (0.55 + 0.6 * p.r), smoothstep(0.35, 0.9, p.g) * 0.85);
	c = mix(c, vec3(0.10, 0.21, 0.03), p.b);
	vec2 e = vec2(0.010, 0.0);
	vec2 g = vec2(texture(pulp, u * 11.0 + 0.31 + e.xy).a - p.a, texture(pulp, u * 11.0 + 0.31 + e.yx).a - p.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x, 0.55, -g.y)), 0.0)).xyz);
	ALBEDO = c;
	SPECULAR = 0.5;
	ROUGHNESS = 0.35;
}
