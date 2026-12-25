// A puff: a few soft cards that shoot out, slow down, open and rise. Torn by the same photographed grain as the steam of the pots.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform vec3 out_ = vec3(0.0, 0.0, 1.0);
uniform float age = 0.0;
uniform float dark = 1.0;
varying float life;
varying vec2 seed;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	seed = c.xy;
	life = clamp(age * 1.25 - c.w * 0.25, 0.0, 1.0);
	vec3 w = MODEL_MATRIX[3].xyz;
	vec3 side = vec3(c.x - 0.5, c.y - 0.4, c.z - 0.5);
	w += (out_ * (0.24 + 0.16 * c.z) + side * 0.22) * (1.0 - exp(-life * 5.0)) + vec3(0.0, 0.24 * life * life, 0.0);
	float size = mix(0.030, 0.115, sqrt(life)) * (0.8 + 0.5 * c.y);
	vec4 q = VIEW_MATRIX * vec4(w, 1.0);
	q.xy += VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * q;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float soft = clamp(1.0 - dot(p, p), 0.0, 1.0);
	float g = texture(grit, UV * 0.38 + seed * 3.7 + vec2(0.0, life * 0.20)).b;
	float a = soft * smoothstep(0.25, 0.80, g * 0.55 + soft * 0.45) * smoothstep(0.0, 0.06, life) * (1.0 - smoothstep(0.35, 1.0, life));
	a *= mix(0.30, 0.85, dark);
	ALBEDO = mix(vec3(0.46, 0.42, 0.38), vec3(0.055, 0.050, 0.050) * (0.6 + g), dark) * a;
	ALPHA = a;
}
