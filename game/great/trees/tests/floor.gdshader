shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#include "../air.gdshaderinc"
#include "../haze.gdshaderinc"
// Only a stand for single trees, not the forest's floor (that is game/great/floor)
uniform sampler2D litter : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float r = length(at.xz);
	VERTEX.y += (sin(at.x * 0.21 + 1.0) * cos(at.z * 0.17) * 0.5 + sin(at.x * 0.9) * sin(at.z * 0.8) * 0.05) * smoothstep(3.0, 14.0, r);
	VERTEX.y += 0.10 * smoothstep(2.3, 0.9, r) + 0.03 * sin(at.x * 2.3) * sin(at.z * 2.9 + 1.0) * smoothstep(0.4, 1.5, r);
	at.y = VERTEX.y;
}

void fragment() {
	vec3 l = mix(texture(litter, at.xz * 0.62).rgb, texture(litter, at.zx * 0.23 + 0.3).rgb, 0.35);
	vec3 e = texture(earth, at.xz * 0.5).rgb;
	vec4 m = texture(moss, at.xz * 0.9);
	float k = texture(moss, at.xz * 0.021).a * 0.6 + texture(moss, at.zx * 0.057).a * 0.4 + 0.12 * (sin(at.x * 0.7 + sin(at.z * 0.5)) * sin(at.z * 0.63 + 1.0));
	vec3 c = mix(e * 1.3, l * vec3(0.62, 0.66, 0.66), smoothstep(0.34, 0.48, k));
	c = mix(c, m.rgb, smoothstep(0.76, 0.86, k + m.a * 0.25));
	ALBEDO = c;
	EMISSION = c * from_sky(vec3(0.0, 1.0, 0.0), 0.75) * 1.5;      // a stand: shade in a wood is full of light from everywhere
	FOG = hazy(at, CAMERA_POSITION_WORLD);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
