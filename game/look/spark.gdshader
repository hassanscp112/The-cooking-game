// Sparks: a few dots that rise from the fire, wander and go out. All of it from the clock, no particles to keep.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
varying float life;

void vertex() {
	float s = float(INSTANCE_ID);
	float a = fract(s * 0.618034);
	float b = fract(s * 0.754878);
	life = fract(TIME * (0.26 + 0.2 * a) + b);
	vec3 w = MODEL_MATRIX[3].xyz;
	w += vec3(cos(s * 2.4), 0.0, sin(s * 2.4)) * (0.05 + 0.22 * b + life * 0.35 * a);
	w.x += sin(life * 9.0 + s) * 0.07 * life + life * life * 0.35;
	w.y += life * (1.1 + 1.5 * a);
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	v.xy += VERTEX.xy * (1.0 - life * 0.5) * smoothstep(0.0, 1.5, -v.z);       // right before your eyes it is still only a spark
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = mix(vec3(1.0, 0.72, 0.22), vec3(0.9, 0.16, 0.02), life);
	ALPHA = step(life, 0.85);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
