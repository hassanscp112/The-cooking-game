// The soft shadow and the thin wet edge round a piece where it goes into the soup. Without it the pieces seem to lie on top.
// Mixed over the soup, never multiplied with it: one of the two ways of drawing shows the whole square of a multiplied card.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec2 p;
varying flat vec4 soup;

void vertex() {
	p = VERTEX.xz;
	soup = vec4(COLOR.rgb * COLOR.rgb * (0.6 + 0.4 * COLOR.rgb), COLOR.a);
}

void fragment() {
	float d = clamp(1.0 - length(p), 0.0, 1.0);
	ALBEDO = soup.rgb * vec3(0.42, 0.26, 0.16);
	ALPHA = d * d * (3.0 - 2.0 * d) * soup.a;
}
