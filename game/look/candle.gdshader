// The flame of a candle: one drop of light that stands on the wick, leans a little and shivers now and then. A card that turns to the eye, drawn in dots.
// For a MultiMesh of quads of one metre, each scaled to its flame (0.026 wide, 0.062 high), its middle where the wick ends. It leaves no depth: the ink draws no line round light.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec2 dots = vec2(16.0, 30.0);
varying float seed;

void vertex() {
	seed = fract(MODEL_MATRIX[3].x * 7.3 + MODEL_MATRIX[3].z * 3.1);
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 eye = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), eye)) * length(MODEL_MATRIX[0].xyz);
	vec3 w = MODEL_MATRIX[3].xyz + side * VERTEX.x + up * (VERTEX.y + 0.34);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 q = (floor(UV * dots) + 0.5) / dots;
	float t = floor(TIME * 12.0) / 12.0 + seed * 40.0;
	float high = 1.0 - q.y;
	float shy = 0.5 + 0.5 * sin(t * 0.7 + seed * 9.0);                    // mostly it stands still
	float tall = 0.90 + 0.07 * sin(t * 2.3) + 0.05 * shy * sin(t * 9.0);
	float x = (q.x - 0.5) * 2.0;
	x += (sin(t * 1.3 + seed * 6.0) * 0.16 + shy * sin(t * 6.1) * 0.07) * high * high;
	float h = clamp(high / tall, 0.0, 1.0);
	float wide = 0.82 * pow(h + 0.02, 0.42) * pow(1.0 - h, 0.80) * 1.45;       // a drop: round below, drawn out above
	float body = 1.0 - abs(x) / max(wide, 0.001);
	vec3 c = vec3(0.95, 0.36, 0.05);
	c = mix(c, vec3(1.0, 0.66, 0.16), step(0.22, body));
	c = mix(c, vec3(1.0, 0.86, 0.46), step(0.45, body) * step(0.12, h) * step(h, 0.86));
	c = mix(c, vec3(1.0, 0.95, 0.74), step(0.66, body) * step(0.20, h) * step(h, 0.62));
	c = mix(c, vec3(0.42, 0.26, 0.20), step(h, 0.13) * step(0.30, body));   // darker where the wick stands
	ALBEDO = c;
	ALPHA = step(0.0, body) * step(high, tall) * (h < 0.13 ? 0.65 : 1.0);
}
