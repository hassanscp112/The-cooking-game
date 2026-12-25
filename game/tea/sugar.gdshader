// A small heap of sugar on the bottom of a glass.
shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;
uniform sampler2D grit : filter_nearest, repeat_enable;
varying vec3 p;

void vertex() {
	p = VERTEX;
	VERTEX.y += (textureLod(grit, VERTEX.xz * 0.23, 0.0).g - 0.5) * 0.30 * step(0.02, VERTEX.y);
}

void fragment() {
	// every crystal on its own is lighter or darker, a few of them flash
	vec2 cell = floor(p.xz * 15.0 + p.y * 4.0);
	float h = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5);
	ALBEDO = vec3(0.80, 0.75, 0.65) * (0.80 + 0.32 * h);
	EMISSION = ALBEDO * (0.06 + 0.25 * step(0.95, h));
}
