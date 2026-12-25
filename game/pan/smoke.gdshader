// Smoke of fat that is too hot, of what burns, and of a singed hood. It moves like steam (liquid/steam.gdshader), but it is thicker and hides what is behind it.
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
	life = fract(TIME * (0.20 + 0.10 * seed) + seed * 7.31);
	vec3 w = MODEL_MATRIX[3].xyz;
	float a = seed * 43.7;
	w += vec3(cos(a), 0.0, sin(a)) * wide * 0.55 * fract(seed * 13.3) * (1.0 - life * 0.3);
	w.x += sin(life * 4.0 + a) * 0.05 * life + life * life * 0.05;
	w.z += cos(life * 3.0 + a * 2.0) * 0.04 * life;
	w.y += 0.02 + life * (0.30 + 0.38 * strong);
	float size = mix(0.045, 0.15, sqrt(life)) * (0.6 + wide * 3.0);
	vec4 q = VIEW_MATRIX * vec4(w, 1.0);
	q.xy += VERTEX.xy * vec2(size, size * 1.5);
	POSITION = PROJECTION_MATRIX * q;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float soft = clamp(1.0 - dot(p, p), 0.0, 1.0);
	float g = texture(grit, UV * 0.42 + vec2(seed * 3.1, seed * 5.7 + life * 0.35)).b;
	float h = texture(grit, UV * 0.65 + vec2(seed * 1.7 - life * 0.12, life * 0.55)).b;
	float a = soft * smoothstep(0.24, 0.74, g * 0.65 + h * 0.55);
	a *= strong * smoothstep(0.0, 0.18, life) * (1.0 - smoothstep(0.45, 1.0, life)) * 0.55;
	vec3 c = mix(lamp * 0.34, lamp * 0.62, smoothstep(0.35, 0.8, h));
	a = clamp(a * 1.35, 0.0, 0.8);
	ALBEDO = c * a;
	ALPHA = a;
}
