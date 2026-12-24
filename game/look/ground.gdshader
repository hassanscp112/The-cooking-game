// The ground: four photo tiles with big visible dots, and a map that says what lies where:
// mud (r), leaves (g), moss (b) and what the camp fire sees (a), so logs, wheels and trunks throw long shadows.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D tile_a : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // trodden earth
uniform sampler2D tile_b : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // leaves
uniform sampler2D tile_c : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // moss
uniform sampler2D tile_d : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // the road's mud
uniform sampler2D map : filter_linear, repeat_disable;
uniform vec4 map_at = vec4(-22.0, -12.0, 44.0, 44.0);     // where it begins, and how wide it is, in metres
uniform float ragged = 1.6;
uniform vec3 fire_at = vec3(0.0, 0.5, 0.0);
uniform vec3 fire_light = vec3(0.0);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec4 m = texture(map, (at.xz - map_at.xy) / map_at.zw);
	vec3 a = texture(tile_a, UV).rgb;
	vec3 b = texture(tile_b, UV).rgb;
	vec3 c = texture(tile_c, UV).rgb;
	vec3 d = texture(tile_d, UV).rgb;
	float bite = (sqrt(dot(a, GREY)) - 0.38) * ragged;      // the dots of one tile bite into its neighbour
	vec3 col = mix(a, d, step(0.5, m.r - bite * step(0.01, m.r)));
	col = mix(col, b, step(0.5, m.g - bite * step(0.01, m.g)));
	col = mix(col, c, step(0.5, m.b - bite * step(0.01, m.b)));
	vec3 to = fire_at - at;
	float d2 = dot(to, to);
	float nl = clamp(dot(face, to) / sqrt(d2 + 0.01) * 0.72 + 0.28, 0.0, 1.0);         // a fire is a big soft light, not a point
	float reach = clamp(1.0 - d2 / 260.0, 0.0, 1.0);
	ALBEDO = col * COLOR.r;
	EMISSION = col * mix(0.45, 1.0, COLOR.r) * fire_light * (nl * m.a * reach * reach / (1.1 + d2 * 0.10));
}
