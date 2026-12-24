// Everything of the place that never moves: up to three photo tiles with big visible dots, laid by the metre.
// The vertex colour says how dark a spot is (r), where the second (g) and third (b) tile lie, and what the fire sees (a).
// The camp fire is worked out here and not by a lamp, so that it can throw the shadows painted into `a` and costs next to nothing.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D tile_a : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_b : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_c : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 repeats = vec3(1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float ragged = 1.6;              // how far the dots of a tile bite into its neighbour
uniform vec3 fire_at = vec3(0.0, 0.5, 0.0);
uniform vec3 fire_light = vec3(0.0);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	vec3 to = fire_at - at;
	float d2 = dot(to, to);
	float nl = clamp(dot(face, to) / sqrt(d2 + 0.01) * 0.72 + 0.28, 0.0, 1.0);         // a fire is a big soft light, not a point
	float reach = clamp(1.0 - d2 / 260.0, 0.0, 1.0);
	ALBEDO = col * COLOR.r;
	EMISSION = col * mix(0.45, 1.0, COLOR.r) * fire_light * (nl * COLOR.a * reach * reach / (1.1 + d2 * 0.10));
}
