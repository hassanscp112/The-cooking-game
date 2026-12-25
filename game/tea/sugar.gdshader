// A small heap of sugar on the bottom of a glass.
shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
varying vec3 p;

void vertex() {
	p = VERTEX;
	VERTEX.y += (textureLod(grit, VERTEX.xz * 0.23, 0.0).g - 0.5) * 0.30 * step(0.02, VERTEX.y);
}

void fragment() {
	float g = texture(grit, p.xz * 0.55 + p.y * 0.2).g;
	ALBEDO = vec3(0.80, 0.75, 0.65) * (0.55 + 0.75 * g);
	EMISSION = ALBEDO * 0.06;
}
