// Juice that has gone into the wood of the board: no shine, a ragged edge, darker towards its rim. It lies flat on the board.
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform vec2 board = vec2(100.0);       // half of the board: nothing hangs over its edge
varying vec3 tint;
varying float strong;
varying vec2 at;
varying float seed;

void vertex() {
	tint = COLOR.rgb;
	strong = COLOR.a;
	seed = float(INSTANCE_ID) * 0.37;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float g = texture(grit, at * 7.0 + seed).b;
	float fine = texture(grit, at * vec2(31.0, 9.0)).b;                    // along the wood
	float r = length(p) + (g - 0.5) * 0.5;
	float in_it = 1.0 - smoothstep(0.56, 0.66, r);
	float rim = smoothstep(0.34, 0.58, r);
	ALBEDO = tint * mix(1.0, 0.72, rim);
	ALPHA = in_it * mix(0.72, 1.0, smoothstep(0.35, 0.65, fine)) * mix(0.72, 0.95, rim) * smoothstep(0.0, 0.6, strong) * 0.92;
}
