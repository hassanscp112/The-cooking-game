// The village in one paint: each corner says which three stuffs it wears (UV2.x, in the order of tools/art/village/shapes.py), how much light its corner
// gets from the sky (r), and how much warm light falls on it from the lanterns and the bread oven when they burn (a), worked out by the builder.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float lamp_power = 0.0;
uniform float ragged = 1.6;
uniform float lit = 1.0;                     // 0 for the trees: they have the camp's tiles and know nothing of these lanterns
uniform float rooms = 1.0;                   // 0: everybody sleeps, the windows are dark
const float GLOW = 11.0;                     // the tile of what shines by itself
const vec3 DYES[16] = {vec3(1.0), vec3(0.66, 0.20, 0.13), vec3(0.80, 0.52, 0.20), vec3(0.24, 0.34, 0.50), vec3(0.42, 0.52, 0.34), vec3(0.84, 0.37, 0.12), vec3(1.0, 0.93, 0.76),
	vec3(0.62, 0.40, 0.56), vec3(0.62, 0.95, 0.42), vec3(0.95, 1.55, 0.98), vec3(0.86, 0.56, 0.26), vec3(0.50, 0.46, 0.44), vec3(0.22, 0.21, 0.21), vec3(0.42, 0.32, 0.22), vec3(1.22, 1.18, 1.06), vec3(1.0)};      // DYES in tools/art/village/shapes.py
varying vec3 at;
varying flat vec4 wears;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 w = floor(UV2 + 0.5);
	wears = vec4(mod(w.x, 32.0) + floor(INSTANCE_CUSTOM.x + 0.5), floor(w.x / 32.0), floor(w.y / 16.0), mod(w.y, 16.0));
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	flat_n = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	vec3 round_n = normalize(NORMAL);
	NORMAL = lit < 0.5 ? flat_n : (wears.x < 0.5 || wears.x > 24.5) && wears.w < 0.5 ? round_n : normalize(mix(flat_n, round_n, smoothstep(0.72, 0.90, dot(flat_n, round_n))));      // straw and hay (0, 25) are soft over their bends; other things keep their edges, and what is round (a trunk, a stone, a dome) shows no hard corners
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec3 a = texture(tiles, vec3(UV, wears.x)).rgb * DYES[int(wears.w)];
	vec3 b = texture(tiles, vec3(UV, wears.y)).rgb;
	vec3 c = texture(tiles, vec3(UV, wears.z)).rgb;
	float bite = sqrt(dot(a, GREY)) - 0.38;                     // the second and third stuff begin in the dark spots of the first
	vec3 col = mix(a, b, step(0.5, COLOR.g - bite * ragged * step(0.01, COLOR.g)));
	col = mix(col, c, step(0.5, COLOR.b - bite * ragged * step(0.01, COLOR.b)));
	vec3 left = past_people(at);
	float shines = step(abs(wears.x - GLOW), 0.5) * lit;
	vec3 warm = vec3(1.0, 0.60, 0.28);
	float burning = lamp_power * (wears.w > 14.5 ? rooms : wears.w > 10.5 ? 0.0 : 1.0);
	EMISSION = col * (COLOR.r * left.x * from_sky(face) + mix(0.35, 1.0, COLOR.r) * left.y * from_sun(at, face) + warm * (2.6 * COLOR.a * lamp_power * lit * (wears.w > 14.5 ? rooms : 1.0)));      // the dye 'room': the lamps in homes, out when everybody sleeps
	float top = max(EMISSION.r, max(EMISSION.g, EMISSION.b)) - 0.42;
	EMISSION *= top > 0.0 ? (0.42 + top / (1.0 + 2.2 * top)) / (0.42 + top) : 1.0;      // pale plaster in the noon sun keeps its stains instead of turning into a white field
	EMISSION = mix(EMISSION, mix(EMISSION * vec3(0.10, 0.095, 0.08), warm * 1.25, burning), shines);      // by day old glass, smoky and dark
	ALBEDO = col * COLOR.r * mix(vec3(1.0), vec3(0.10, 0.095, 0.08), shines);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
