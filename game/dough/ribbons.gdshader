// Drawn after the ink, like strand.gdshader: something this thin would be all outline.
// Noodles the knife has just sliced off a folded sheet: every one still lies folded as the sheet was, and comes loose when hands shake them up.
// VERTEX: where a corner is while it lies folded, CUSTOM0: where it is in the loose nest, CUSTOM1: across -1..1, up or down -1..1, which strip, how far along
shader_type spatial;
render_mode specular_disabled, cull_disabled, depth_draw_always;
#include "res://dough/dough.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform float kneaded = 1.0;
uniform float flour = 0.4;
uniform float loose[128];               // 0 folded .. 1 in the nest, for every strip
uniform float aimed = 0.0;
uniform float stays = 1.0;               // they melt into the bundle that has just taken over
uniform vec3 colour : source_color = vec3(0.84, 0.76, 0.58);

varying vec4 which;
varying float free_;

float hash(float a) {
	return fract(sin(a * 12.9898) * 43758.5453);
}

void vertex() {
	which = CUSTOM1;
	float n = CUSTOM1.z;
	float much = loose[int(n + 0.5)];
	float late = abs(CUSTOM1.w - 0.5) * 0.7 * hash(n + 3.0);     // it doesn't open all along at the same moment
	free_ = smoothstep(0.0, 1.0, clamp(much * 1.4 - late, 0.0, 1.0));
	float up = sin(free_ * PI) * (0.026 + 0.050 * hash(n));
	vec3 way = CUSTOM0.xyz;
	VERTEX = mix(VERTEX, way, free_) + vec3(0.0, up, 0.0);
	VERTEX.xz += vec2(hash(n + 7.0) - 0.5, hash(n + 11.0) - 0.5) * 0.05 * sin(free_ * PI);
}

void fragment() {
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 n = normalize(cross(dx, dy));
	n *= sign(dot(n, VIEW));
	vec4 p = texture(paint, UV);
	float side = smoothstep(0.90, 0.99, abs(which.x));           // where the knife went: no flour, and one sees that it is moist
	vec2 wx = vec2(dFdx(which.x), dFdy(which.x));
	float px = 1.0 / max(length(wx), 0.0001);                    // half of it is so many small pixels wide
	vec3 across = dx * wx.x + dy * wx.y;
	across = length(across) > 1e-7 ? normalize(across) : vec3(0.0);
	float fine = smoothstep(1.1, 2.6, abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 * 0.0026 / max(-VERTEX.z, 0.05));      // too far away to tell one from the next: they melt together instead of flickering
	n = mix(n, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), mix(0.85, 0.25, max(fine, free_)));
	NORMAL = normalize(n + across * which.x * 0.7 * free_ * (1.0 - side));      // a loose one looks round
	vec3 c = dough_skin(p, kneaded, flour * (1.0 - side), 1.0 - side);
	c *= 1.0 - 0.10 * side * fine;
	c *= 1.0 - (0.45 * (1.0 - free_) + 0.15) * fine * side * smoothstep(0.55, 1.0, abs(which.y));     // the layers lie on each other
	c = mix(c, colour * (0.92 + 0.16 * p.a), 0.85 * free_ * (1.0 - 0.3 * side));      // the nest's noodles are paler, see strand.gdshader
	c *= mix(0.86, 0.95, free_) + 0.18 * mix(0.5, hash(which.z), max(fine, free_));
	float line = 1.0 - smoothstep(0.5, 1.3, (1.0 - abs(which.x)) * px);          // one pixel between two of them
	c *= 1.0 - mix(0.34, 0.55, free_) * (1.0 - side) * line * smoothstep(1.0, 2.2, px);
	ALBEDO = c;
	EMISSION = c * (0.07 * free_ + vec3(1.0, 0.88, 0.70) * 0.11 * aimed);
	ALPHA = stays;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.62 + 0.38, 0.0, 1.0) / PI;
}
