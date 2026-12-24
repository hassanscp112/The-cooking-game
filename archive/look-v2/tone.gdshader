// The last step: film-like colour, few colour steps with a fine checker between them, big square pixels.
shader_type canvas_item;

uniform vec2 small_size = vec2(640.0, 360.0);
uniform float exposure = 1.0;
uniform float saturation = 0.78;
uniform float steps = 32.0;
uniform float grain = 1.0;        // 1: a checker between the colour steps, 0: only a breath of it, so fog has no rings
uniform float corners = 0.55;

float b2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
float bayer(vec2 p) { return b2(0.5 * p) * 0.25 + b2(p); }

void fragment() {
	vec2 q = UV * small_size;
	vec2 cell = floor(q);
	// when a small pixel is not a whole number of screen pixels, only its rim is softened
	vec2 w = fwidth(q);
	vec2 f = clamp((fract(q) - (1.0 - w)) / max(w, 1e-4), 0.0, 1.0);
	vec3 c = texture(TEXTURE, (cell + 0.5 + f) / small_size).rgb;
	c *= exposure;
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.35);             // deeper darks, softer lights
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(g), c, saturation);
	c = floor(c * steps + 0.5 + (bayer(cell) - 0.47) * mix(0.35, 0.9, grain)) / steps;
	vec2 m = UV - 0.5;
	c *= 1.0 - corners * dot(m, m) * 2.0;                   // after the steps, or the dark corners get rings
	COLOR = vec4(c, 1.0);
}
