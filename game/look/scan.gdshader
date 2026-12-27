// Everything of the place that never moves: up to three photo tiles with big visible dots, laid by the metre.
// The vertex colour says how dark a spot is (r), where the second (g) and third (b) tile lie, and what the fire sees (a).
// The camp fire is worked out here and not by a lamp, so that it can throw the shadows painted into `a` and costs next to nothing.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "evening.gdshaderinc"
#include "carved.gdshaderinc"
uniform sampler2D tile_a : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_b : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_c : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 repeats = vec3(1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float ragged = 1.6;              // how far the dots of a tile bite into its neighbour
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	carved_p = carved_at(VERTEX);
	carved_n = carved_side(NORMAL);
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));      // every face is flat, and corners can be shared
	NORMAL = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec3 a = texture(tile_a, UV * repeats.x).rgb;
	vec3 b = texture(tile_b, UV * repeats.y).rgb;
	vec3 c = texture(tile_c, UV * repeats.z).rgb;
	float bite = sqrt(dot(a, GREY)) - 0.38;
	vec3 col = mix(a, b, step(0.5, COLOR.g - bite * ragged * step(0.01, COLOR.g)));
	col = mix(col, c, step(0.5, COLOR.b - bite * ragged * step(0.01, COLOR.b))) * tint;
	col = carve(col, carved_p, carved_n);
	ALBEDO = col * COLOR.r;
	vec3 left = past_people(at);
	EMISSION = col * (COLOR.r * left.x * from_sky(face) + mix(0.35, 1.0, COLOR.r) * left.y * from_sun(at, face) + mix(0.45, 1.0, COLOR.r) * (1.0 - 0.35 * COLOR.b) * left.z * from_fire(at, face, COLOR.a, 0.0));     // moss drinks the red
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
