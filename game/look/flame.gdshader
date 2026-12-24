// One tongue of the camp fire: a card that turns to the eye, drawn in big dots and hard steps of colour, twelve pictures a second.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled, shadows_disabled;

uniform sampler2D grit : filter_linear, repeat_enable;     // a stone scan: its dark and light spots tear the flame apart
uniform vec2 dots = vec2(26.0, 44.0);
varying float seed;

void vertex() {
	seed = fract(MODEL_MATRIX[3].x * 7.3 + MODEL_MATRIX[3].z * 3.1);
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)) * length(MODEL_MATRIX[0].xyz);
	vec3 w = MODEL_MATRIX[3].xyz + side * VERTEX.x + up * (VERTEX.y + 0.5);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 q = (floor(UV * dots) + 0.5) / dots;
	float t = floor(TIME * 12.0) / 12.0 + seed * 9.0;
	float high = 1.0 - q.y;
	float a = texture(grit, vec2(q.x * 0.16 + seed, q.y * 0.11 + t * 0.13)).g;
	float b = texture(grit, vec2(q.x * 0.31 + seed * 3.0, q.y * 0.17 + t * 0.24)).g;
	float torn = (a + b) * 2.6 - 1.15;                       // about -0.5 to 0.5
	float x = (q.x - 0.5) * 2.0 + (sin(t * 2.3 + high * 5.0) * 0.16 + torn * 0.5) * high;
	float wide = 0.34 + 0.38 * (1.0 - high) * (1.0 - high) + 1.5 * high * (1.0 - high) * (1.0 - high * 0.55);      // a drop: narrow foot, belly, a point on top
	float body = (1.0 - abs(x) / (wide * (1.0 - high * high) + 0.02)) * 0.9 - high * 0.22 + torn * (0.25 + high * 0.9) + 0.35 * (1.0 - high) * (1.0 - high);
	body *= smoothstep(0.0, 0.06, high);
	vec3 c = vec3(0.42, 0.045, 0.01);
	c = mix(c, vec3(0.86, 0.17, 0.015), step(0.28, body));
	c = mix(c, vec3(1.0, 0.42, 0.04), step(0.42, body));
	c = mix(c, vec3(1.0, 0.74, 0.18), step(0.60, body));
	c = mix(c, vec3(1.0, 0.93, 0.62), step(0.82, body));
	ALBEDO = c;
	ALPHA = step(0.17, body);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
