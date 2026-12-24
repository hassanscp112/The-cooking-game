// Fish and hoods: the kitchen's painted look, wet, and alive.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

#include "bend.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wet = 1.0;

void vertex() {
	vec3 n = NORMAL;
	VERTEX = alive(VERTEX, n);
	NORMAL = n;
}

void fragment() {
	vec3 c = texture(paint, UV).rgb * tint;
	ALBEDO = c * mix(1.0, 0.86, wet);
	SPECULAR = 0.55 * wet;
	ROUGHNESS = 0.36;
}
