// Smoke over the manqal: the steam of the soup (liquid/steam.gdshader), but thinner, bluer and carried off to one side.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform vec3 lamp : source_color = vec3(1.0, 0.78, 0.55);
varying float life;
varying float seed;
varying float strong;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	strong = INSTANCE_CUSTOM.y;
	float wide = INSTANCE_CUSTOM.z;
	life = fract(TIME * (0.24 + 0.12 * seed) + seed * 7.31);
	vec3 w = MODEL_MATRIX[3].xyz;
	float a = seed * 43.7;
	w += vec3(cos(a) * 0.4, 0.0, sin(a)) * wide * fract(seed * 13.3) * (1.0 - life * 0.3);
	w.x += sin(life * 4.0 + a) * 0.05 * life + life * life * 0.10;
	w.z += cos(life * 3.0 + a * 2.0) * 0.04 * life + life * life * 0.16;
	w.y += 0.01 + life * (0.30 + 0.35 * strong);
	float size = mix(0.030, 0.14, sqrt(life)) * (0.7 + wide * 2.0);
	vec4 q = VIEW_MATRIX * vec4(w, 1.0);
	q.xy += VERTEX.xy * vec2(size, size * 1.6);
	POSITION = PROJECTION_MATRIX * q;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float soft = clamp(1.0 - dot(p, p), 0.0, 1.0);
	float g = texture(grit, UV * 0.42 + vec2(seed * 3.1, seed * 5.7 + life * 0.35)).b;
	float h = texture(grit, UV * 0.65 + vec2(seed * 1.7 - life * 0.12, life * 0.55)).b;
	float a = soft * soft * smoothstep(0.40, 1.0, g * 0.65 + h * 0.55);
	a *= strong * smoothstep(0.0, 0.15, life) * (1.0 - smoothstep(0.40, 1.0, life)) * 0.55;
	ALBEDO = mix(vec3(0.30, 0.34, 0.40), lamp, 0.30) * 0.34 * a;
	ALPHA = a * 0.55;
}
