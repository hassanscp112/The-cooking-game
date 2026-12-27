// The village in one paint: each corner says which three stuffs it wears (UV2.x, in the order of tools/art/village/shapes.py), how much light its corner
// gets from the sky (r), and how much warm light falls on it from the lanterns and the bread oven when they burn (a), worked out by the builder.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float lamp_power = 0.0;
uniform float ragged = 1.6;
uniform float lit = 1.0;                     // 0 for the trees: they have the camp's tiles and know nothing of these lanterns
const float GLOW = 11.0;                     // the tile of what shines by itself
varying vec3 at;
varying flat vec4 wears;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = floor(UV2.x + 0.5);
	wears = vec4(mod(w, 16.0) + floor(INSTANCE_CUSTOM.x + 0.5), mod(floor(w / 16.0), 16.0), floor(w / 256.0), step(0.5, UV2.y));
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec3 a = texture(tiles, vec3(UV, wears.x)).rgb;
	vec3 b = texture(tiles, vec3(UV, wears.y)).rgb;
	vec3 c = texture(tiles, vec3(UV, wears.z)).rgb;
	float bite = sqrt(dot(a, GREY)) - 0.38;
	vec3 col = mix(a, b, step(0.5, COLOR.g - bite * ragged * step(0.01, COLOR.g)));
	col = mix(col, c, step(0.5, COLOR.b - bite * ragged * step(0.01, COLOR.b)));
	vec3 left = past_people(at);
	float shines = step(abs(wears.x - GLOW), 0.5) * lit;
	vec3 warm = vec3(1.0, 0.60, 0.28);
	EMISSION = col * (COLOR.r * left.x * from_sky(face) + mix(0.35, 1.0, COLOR.r) * left.y * from_sun(at, face) + warm * (2.6 * COLOR.a * lamp_power * lit));
	EMISSION = mix(EMISSION, mix(EMISSION * vec3(0.20, 0.19, 0.15), warm * 1.25, lamp_power), shines);      // by day old glass, smoky and dark
	ALBEDO = col * COLOR.r * mix(vec3(1.0), vec3(0.20, 0.19, 0.15), shines);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
