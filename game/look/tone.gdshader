// The last step over the small picture, with the arithmetic of Scrapshift's look kit (retro_post.gdshader):
// 32 steps of colour, a grain, and dark corners that come after the steps, or they would show as rings.
shader_type canvas_item;

uniform vec2 small_size = vec2(640.0, 360.0);
uniform float exposure = 1.0;
uniform float color_levels = 32.0;
uniform float grain = 1.0;            // 1: even steps through a 4x4 checker, 0: finer steps in the dark with a breath of noise
uniform float plain = 0.0;            // 1: for those who don't like dots: no steps of colour, no grain, and the dots run into each other
uniform float vignette = 0.4;
uniform float saturation = 0.96;

const float BAYER[16] = float[](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

void fragment() {
	vec2 q = UV * small_size;
	vec2 cell = floor(q);
	// when a small pixel is not a whole number of screen pixels, only its rim is softened
	vec2 w = fwidth(q);
	vec2 f = clamp((fract(q) - (1.0 - w)) / max(w, 1e-4), 0.0, 1.0);
	vec3 col = texture(TEXTURE, mix((cell + 0.5 + f) / small_size, UV, plain)).rgb * exposure;
	col = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturation);
	ivec2 p = ivec2(cell) % 4;
	float bayer = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0 - 0.5;
	vec3 even = floor(col * (color_levels - 1.0) + 0.5 + bayer) / (color_levels - 1.0);
	float n = fract(52.9829189 * fract(dot(cell, vec2(0.06711056, 0.00583715))));
	vec3 deep = sqrt(max(col, vec3(0.0))) + (n - 0.5) / (color_levels - 1.0);
	deep = floor(deep * (color_levels - 1.0) + 0.5) / (color_levels - 1.0);
	col = mix(mix(deep * deep, even, grain), col + (n - 0.5) / 255.0, plain);
	vec2 c = UV - 0.5;
	col *= 1.0 - vignette * dot(c, c) * 2.0;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
