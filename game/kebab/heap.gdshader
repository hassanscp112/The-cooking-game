// A mound of minced meat, or of any filling, in a bowl. Coloured like the meat on a skewer.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

#include "mince.gdshaderinc"
uniform vec3 warmth = vec3(0.40, 0.205, 0.085);

void fragment() {
	vec3 raw;
	vec3 done;
	float high;
	mince(UV, 0.5 + 0.5 * sin(UV.x * 9.0 + 2.0 * sin(UV.y * 5.0)) * sin(UV.y * 8.0 + 1.0), raw, done, high);
	ALBEDO = raw;
	SPECULAR = 0.22 * smoothstep(0.45, 0.85, high);
	ROUGHNESS = 0.42;
	float e = 1.0 / 128.0;
	float hx = textureLod(grains, UV + vec2(e, 0.0), 0.0).r - high;
	float hy = textureLod(grains, UV + vec2(0.0, e), 0.0).r - high;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(hx, 0.0, hy, 0.0)).xyz * mix(0.8, 0.45, worked));
	IRRADIANCE = vec4(warmth, 1.0);
}
