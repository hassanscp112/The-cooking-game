// Steam: a few big soft cards that rise, open up and are gone. Their shape is a photographed grain, torn open by a second one.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform vec3 lamp : source_color = vec3(1.0, 0.78, 0.55);
varying float life;
varying float seed;
varying float strong;
varying flat float smoke;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	strong = INSTANCE_CUSTOM.y;
	smoke = INSTANCE_CUSTOM.a;
	float wide = INSTANCE_CUSTOM.z;
	life = fract(TIME * (0.20 + 0.10 * seed) + seed * 7.31);
	vec3 w = MODEL_MATRIX[3].xyz;
	float a = seed * 43.7;
	w += vec3(cos(a), 0.0, sin(a)) * wide * 0.55 * fract(seed * 13.3) * (1.0 - life * 0.3);
	w.x += sin(life * 4.0 + a) * 0.05 * life + life * life * 0.05;
	w.z += cos(life * 3.0 + a * 2.0) * 0.04 * life;
	w.y += 0.02 + life * (0.22 + 0.30 * strong) * (1.0 + 0.5 * smoke);
	float size = strong > 0.001 ? mix(0.045, 0.15, sqrt(life)) * (0.6 + wide * 3.0) : 0.0;
	vec4 q = VIEW_MATRIX * vec4(w, 1.0);
	q.xy += VERTEX.xy * vec2(size, size * 1.5);
	POSITION = PROJECTION_MATRIX * q;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float soft = clamp(1.0 - dot(p, p), 0.0, 1.0);
	float h = texture(grit, UV * 0.33 + vec2(seed * 1.7 - life * 0.10, life * 0.30)).b;
	vec2 curl = vec2(h - 0.5, 0.0) * 0.30 * (0.4 + life);      // it winds on its way up
	float g = texture(grit, vec2(UV.x * 0.50, UV.y * 0.26) + curl + vec2(seed * 3.1, seed * 5.7 + life * 0.30)).b;
	float a = soft * soft * (0.35 * smoothstep(0.35, 0.95, g) + 0.85 * smoothstep(0.44, 0.74, g * 0.75 + h * 0.30));
	a *= strong * smoothstep(0.0, 0.18, life) * (1.0 - smoothstep(0.40, 1.0, life)) * (smoke > 0.5 ? 0.55 : 1.25);
	// it adds light and hides little: over a bright soup it must not look like smoke
	ALBEDO = mix(vec3(0.42, 0.44, 0.46), lamp, 0.45) * 0.50 * a;
	ALPHA = a * 0.50;
	if (smoke > 0.5) {                                          // this one hides, and is brown
		ALBEDO = vec3(0.125, 0.092, 0.066) * a * 1.3;
		ALPHA = a * 1.3;
	}
}
