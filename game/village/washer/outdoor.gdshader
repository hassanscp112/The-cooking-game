// What moves outside the washer's house: hoods and sheets on the lines, the water wheel. The washer's own tiles in the light of the village (village.gdshader).
// Cloth lets the sun through, and whoever walks between the lines pushes it aside.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "../../look/evening.gdshaderinc"
#include "sway.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float thin = 0.0;                    // 1: it is cloth
varying vec3 at;
varying flat vec2 wears;
varying vec3 rounded;

void vertex() {
	at = swing((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, NORMAL, mat3(MODEL_MATRIX));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	vec2 o = COLOR.rg * 2.0 - 1.0;                             // the real normal, as an octahedron laid flat
	vec3 n = vec3(o.x, 1.0 - abs(o.x) - abs(o.y), o.y);
	n.xz -= vec2(n.x >= 0.0 ? 1.0 : -1.0, n.z >= 0.0 ? 1.0 : -1.0) * max(-n.y, 0.0);
	rounded = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * normalize(n);
	float w = floor(UV2.x + 0.5);
	wears = vec2(mod(w, 64.0), mod(floor(w / 64.0), 64.0));
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = n.z < 0.0 ? -n : n;
	NORMAL = normalize(mix(n, normalize(rounded), 0.85 * thin));       // boards have edges, cloth has none
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 a = texture(tiles, vec3(UV, wears.x)).rgb;
	vec3 b = texture(tiles, vec3(UV, wears.y)).rgb;
	float bite = sqrt(dot(a, vec3(0.3, 0.59, 0.11))) - 0.38;
	vec3 col = mix(a, b, step(0.5, COLOR.b - bite * 1.2 * step(0.01, COLOR.b)));
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))), 0.18 * thin);        // washed a hundred times
	vec3 left = past_people(at);
	vec3 through = from_sun(at, -face) * thin * 0.45 * col / (dot(col, vec3(0.34)) + 0.12) * 0.42;
	EMISSION = col * 0.86 * (left.x * from_sky(face) + left.y * (from_sun(at, face) + through));
	ALBEDO = col * 0.8;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
