// The flames of the camp fire (from look/flame.gdshader), now as strong as the wood under them. INSTANCE_CUSTOM.x: 0..1, y: its own number.
// A few wide cards that turn to the eye, each with a row of tongues, drawn in big dots and hard steps of colour, twelve pictures a second.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled, shadows_disabled;

uniform sampler2D grit : filter_linear, repeat_enable;     // a stone scan: its dark and light spots tear the flame apart
uniform float dot_size = 0.0185;                         // metres: the dots stay the same however high the flame
varying float seed;
varying float heat;
varying vec2 dots;

void vertex() {
	seed = fract(INSTANCE_CUSTOM.y);
	heat = INSTANCE_CUSTOM.x;
	dots = max(vec2(6.0), floor(vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz)) / dot_size));
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)) * length(MODEL_MATRIX[0].xyz);
	vec3 w = MODEL_MATRIX[3].xyz + side * VERTEX.x + up * (VERTEX.y + 0.5);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

float rough(vec2 p) {
	return clamp((texture(grit, p).g - 0.28) * 2.4 + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 q = (floor(UV * dots) + 0.5) / dots;
	float t = floor(TIME * 12.0) / 12.0 + seed * 40.0;
	float high = 1.0 - q.y;
	float x = (q.x - 0.5) * 2.0;
	x += (sin(t * 2.1 + high * 4.0) * 0.10 + sin(t * 3.7 + high * 9.0 + seed * 6.0) * 0.05) * high;      // the whole fire leans
	x += (rough(vec2(q.x * 0.10 + seed, high * 0.12 - t * 0.16)) - 0.5) * 0.36 * high;                     // and every tongue on its own
	float tongues = 0.0;
	for (int i = 0; i < 5; i++) {
		float k = float(i) - 2.0;
		float own = sin(t * (1.7 + 0.5 * float(i)) + float(i) * 2.4 + seed * 9.0);
		float tall = (0.92 - 0.15 * k * k) * (0.80 + 0.20 * own) ;
		float mid = k * 0.30 + 0.05 * own;
		float h = clamp(high / tall, 0.0, 1.0);
		float wide = 0.27 * pow(1.0 - h, 0.65) * (0.75 + 0.6 * h);
		tongues = max(tongues, (1.0 - h) * 0.9 + 0.35 - abs(x - mid) / (wide + 0.015) * 0.62);
	}
	float torn = rough(vec2(q.x * 0.22 + seed, high * 0.16 - t * 0.30));
	float body = min(tongues, 1.15 - abs(x) * 0.9) - (1.0 - torn) * (0.10 + 0.55 * high);
	body -= (1.0 - heat) * 0.16;                                         // a poor one is thin and red
	body -= smoothstep(0.10, 0.0, high) * (0.25 + abs(x)) ;               // it has no straight foot
	vec3 c = vec3(0.36, 0.030, 0.008);
	c = mix(c, vec3(0.80, 0.13, 0.012), step(0.20, body));
	c = mix(c, vec3(1.0, 0.34, 0.03), step(0.36, body));
	c = mix(c, vec3(1.0, 0.62, 0.10), step(0.58, body));
	c = mix(c, vec3(1.0, 0.86, 0.38), step(0.80, body));
	ALBEDO = c;
	ALPHA = step(0.10, body);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
