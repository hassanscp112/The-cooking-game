// The springy pole: tiles and fire light as in look/scan.gdshader, but it bows under what hangs on it.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
uniform sampler2D tile_a : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_b : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 foot = vec3(0.0);           // where it stands, in its own space
uniform float reach = 1.45;              // from there to its tip, level
uniform vec3 bow = vec3(0.0);            // how far the tip has moved
varying vec3 at;

void vertex() {
	float s = clamp(length(VERTEX.xz - foot.xz) / reach, 0.0, 1.1);
	VERTEX += bow * s * s;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 a = texture(tile_a, UV).rgb;
	float bite = sqrt(dot(a, vec3(0.3, 0.59, 0.11))) - 0.38;
	vec3 c = mix(a, texture(tile_b, UV).rgb, step(0.5, COLOR.b - bite * 1.6 * step(0.01, COLOR.b))) * tint;
	ALBEDO = c * COLOR.r;
	EMISSION = c * (COLOR.r * from_sky(face) + mix(0.45, 1.0, COLOR.r) * from_fire(at, face, COLOR.a, 0.0));
}
