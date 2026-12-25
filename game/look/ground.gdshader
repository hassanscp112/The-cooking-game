// The ground: four photo tiles with big visible dots, and a map that says what lies where:
// mud (r), leaves (g), moss (b) and what the camp fire sees (a), so logs, wheels and trunks throw long shadows.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "evening.gdshaderinc"
uniform sampler2D tile_a : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // trodden earth
uniform sampler2D tile_b : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // leaves
uniform sampler2D tile_c : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // moss
uniform sampler2D tile_d : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // the road's mud
uniform sampler2D tile_e : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;      // the stony paths out in the forest
uniform sampler2D map : filter_linear, repeat_disable;
uniform sampler2D map_wide : filter_linear, repeat_disable;      // the same for the whole land, coarser. UV2.x says which of the two a piece reads
uniform sampler2D wet : filter_linear, repeat_disable, hint_default_black;                    // 0 dry, 1 under water
uniform vec4 map_at = vec4(-22.0, -12.0, 44.0, 44.0);     // where it begins, and how wide it is, in metres
uniform vec4 wide_at = vec4(-62.0, -46.0, 104.0, 104.0);
uniform float ragged = 1.6;
varying vec3 at;
varying flat float far_out;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	far_out = step(0.5, UV2.x);
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec4 m = far_out > 0.5 ? textureLod(map_wide, (at.xz - wide_at.xy) / wide_at.zw, 0.0) : textureLod(map, (at.xz - map_at.xy) / map_at.zw, 0.0);
	// too steep for leaves to lie on: bare stony earth and moss, seen from the side so nothing gets drawn long
	float steep = step(face.y, 0.70);
	vec2 uv = mix(UV, vec2(abs(face.x) > abs(face.z) ? at.z : at.x, -at.y) * 0.5, steep);
	m.g *= 1.0 - steep;
	m.b = max(m.b, steep * 0.52);
	vec3 a = texture(tile_a, uv).rgb;
	a = mix(a, texture(tile_e, uv).rgb, step(0.5, smoothstep(10.0, 16.0, distance(at.xz, fire_at.xz)) - (sqrt(dot(a, GREY)) - 0.38) * 1.2));      // where nobody cooks the trodden earth is paler and full of small stones
	vec3 b = texture(tile_b, uv).rgb;
	vec3 c = texture(tile_c, uv).rgb;
	vec3 d = texture(tile_d, uv).rgb;
	float bite = (sqrt(dot(a, GREY)) - 0.38) * ragged;      // the dots of one tile bite into its neighbour
	vec3 col = mix(a, d, step(0.5, m.r - bite * step(0.01, m.r)));
	col = mix(col, b, step(0.5, m.g - bite * step(0.01, m.g)));
	col = mix(col, c, step(0.5, m.b - bite * step(0.01, m.b)));
	float lum = sqrt(dot(col, GREY));
	float stands = far_out > 0.5 ? 0.0 : textureLod(wet, (at.xz - map_at.xy) / map_at.zw, 0.0).r;
	float water = stands;
	float damp = smoothstep(0.15, 0.6, water);
	water = step(0.5, water + (0.34 - lum) * 1.3 * step(0.02, water));       // it stands in the low, dark dots first
	vec3 to = fire_at - at;
	float d2 = dot(to, to);
	col *= 1.0 - 0.35 * damp;
	// still water: the pale air between the trees where one looks along it, dark leaves where one looks down, and the fire as a long broken streak
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	vec3 up = normalize(vec3((a.r - b.g) * 0.10, 1.0, (c.g - a.b) * 0.10));
	vec3 back = reflect(look, up);
	float way = atan(back.x, back.z);
	float trunk = step(0.46, texture(tile_a, vec2(way * 0.55, back.y * 0.12)).g * 1.6 + 0.25 * sin(way * 17.0));      // and the trunks stand in it upside down
	vec3 shine = air * mix(0.95, 0.34, smoothstep(0.10, 0.75, back.y)) * mix(1.0, 0.58, trunk) * mix(0.75, 1.0, smoothstep(0.55, 0.8, stands));
	vec2 aim = normalize(to.xz);
	float off = 1.0 - dot(normalize(back.xz + 1e-4), aim);
	float streak = exp(-off * 60.0) * exp(-pow((back.y - to.y / sqrt(d2)) * 2.6, 2.0));
	shine += fire_light * vec3(0.30, 0.27, 0.16) * streak * m.a * mix(0.12, 1.0, step(0.40, lum + 0.2 * sin(at.y * 90.0 + TIME))) * 5.0 / (6.0 + d2);
	water *= step(-0.2, -abs(face.y - 1.0));
	ALBEDO = mix(col, col * 0.25, water) * COLOR.r;
	vec3 left = past_people(at);
	vec3 lit = col * (COLOR.r * left.x * from_sky(face) + mix(0.35, 1.0, COLOR.r) * left.y * from_sun(at, face) + mix(0.45, 1.0, COLOR.r) * left.z * from_fire(at, face, m.a, 0.0));
	EMISSION = mix(lit, shine * mix(0.6, 1.0, COLOR.r), water);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
