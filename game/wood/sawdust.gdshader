// A heap of sawdust: crumbs, close together in the middle and strewn thin at the rim, so it never looks like a board.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back, depth_draw_never;       // not in the depth picture, or every crumb at the rim gets an ink line

const float CRUMB = 0.0065;                  // metres
varying vec2 own;
varying vec3 at;

float some(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.y);
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(i), some(i + vec2(1, 0)), f.x), mix(some(i + vec2(0, 1)), some(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	own = VERTEX.xz * 2.0;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = floor(at.xz / CRUMB) + 700.0;
	float one = some(cell);
	float far = length(own) + (soft(at.xz * 14.0 + 40.0) - 0.5) * 0.55;      // no round rim
	if (one > 1.0 - smoothstep(0.45, 0.95, far)) {
		discard;
	}
	float light = some(cell.yx + 91.0);
	vec3 c = mix(vec3(0.80, 0.56, 0.32), vec3(1.0, 0.80, 0.52), light);
	c *= 0.84 + 0.3 * soft(at.xz * 30.0);
	ALBEDO = c;
	ALPHA = 1.0;
}
