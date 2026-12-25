// Sparks (from look/spark.gdshader): a few always, a handful when wood falls in. `burst` is the clock's time of that, `much` how many rise by themselves
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
uniform float much = 1.0;
uniform float since = 99.0;                  // seconds since something fell in
varying float life;

void vertex() {
	float s = float(INSTANCE_ID);
	float a = fract(s * 0.618034);
	float b = fract(s * 0.754878);
	bool calm = INSTANCE_ID < 14;
	life = calm ? fract(TIME * (0.26 + 0.2 * a) + b) : clamp(since / (0.7 + 0.9 * b), 0.0, 1.0);
	if (calm && b > much || !calm && since > 2.0) {
		life = 1.0;
	}
	vec3 w = MODEL_MATRIX[3].xyz;
	w += vec3(cos(s * 2.4), 0.0, sin(s * 2.4)) * (0.05 + 0.22 * b + life * (calm ? 0.35 : 0.55) * a);
	w.x += sin(life * 9.0 + s) * 0.07 * life + life * life * 0.35;
	w.y += life * (1.1 + 1.5 * a) - (calm ? 0.0 : 0.25);
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	v.xy += VERTEX.xy * (1.0 - life * 0.5);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = mix(vec3(1.0, 0.72, 0.22), vec3(0.9, 0.16, 0.02), life);
	ALPHA = step(life, 0.85);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
