// Smoke, all of it from the clock. Close to it there is only a thin breath that begins above the pot; from the forest it is a pale column
// over the trees that shows the way home. `fresh`: new wood smokes before it catches.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform float fresh = 0.0;
uniform float much = 1.0;
uniform vec3 colour = vec3(0.50, 0.50, 0.49);
varying float life;
varying float seen;
varying float own;

void vertex() {
	float s = float(INSTANCE_ID);
	own = fract(s * 0.618034);
	bool low = INSTANCE_ID < 7;                                 // these belong to fresh wood and stay near the fire
	life = fract(TIME * (low ? 0.30 : 0.060) + own);
	vec3 w = MODEL_MATRIX[3].xyz;
	float tall = low ? 1.7 : 15.0;
	w.y += (low ? 0.28 : 1.6) + life * tall;
	w.x += sin(life * (low ? 5.0 : 7.0) + own * 9.0) * (0.10 + life * (low ? 0.16 : 0.7)) + life * life * (low ? 0.35 : 3.2);
	w.z += cos(life * 4.0 + own * 5.0) * life * (low ? 0.10 : 0.6);
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	float far = length(v.xyz);
	seen = low ? fresh * 0.50 : much * 0.55 * smoothstep(5.0, 16.0, far);
	v.xy += VERTEX.xy * (low ? 0.26 + life * 0.55 : 1.0 + life * 3.6);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 q = (floor(UV * 26.0) + 0.5) / 26.0;
	float r = 1.0 - length(q - 0.5) * 2.0;
	float torn = texture(grit, q * 0.35 + vec2(own, own * 3.0 - TIME * 0.02)).g;
	float a = clamp(r * 1.5 - (0.30 - torn) * 2.2, 0.0, 1.0) * smoothstep(0.0, 0.16, life) * smoothstep(1.0, 0.45, life);
	ALBEDO = colour * (0.8 + 0.5 * torn);
	ALPHA = floor(a * 5.0 + 0.5) / 5.0 * seen;
}
