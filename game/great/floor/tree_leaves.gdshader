// And its leaves, high up: lit from behind, moving a little.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
#include "light.gdshaderinc"
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 at;
varying vec3 face;
varying flat float luck;

void vertex() {
	float t = wood_wet.w;
	vec3 v = VERTEX;
	v += COLOR.g * (0.4 + wood_wet.z) * vec3(0.03 * sin(t * 1.7 + v.x), 0.05 * sin(t * 2.1 + v.z * 1.3), 0.03 * cos(t * 1.3 + v.y));
	VERTEX = v;
	at = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	face = NORMAL;
	luck = COLOR.b;
}

void fragment() {
	vec4 c = texture(leaves, UV, -1.0);
	vec2 wide = fwidth(UV) * 768.0;
	if (c.a * (1.0 + max(log2(max(wide.x, wide.y)), 0.0) * 0.07) < 0.45) {
		discard;
	}
	vec3 col = c.rgb * vec3(0.72, 0.66, 0.70) * (0.84 + 0.32 * fract(luck * 7.3));
	col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.72);
	vec3 n = normalize(face);
	float see = clamp(dot(normalize(at - CAMERA_POSITION_WORLD), wood_sun_to), 0.0, 1.0);
	ALBEDO = col;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	EMISSION = col * from_sky(n, 0.35 + 0.65 * COLOR.r) + col * vec3(0.84, 0.86, 0.56) * (wood_up * 0.45 + wood_sun * (0.08 + 0.20 * see * see) * (0.25 + 0.75 * COLOR.r));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += vec3(max(dot(NORMAL, LIGHT), 0.0)) * ATTENUATION * wood_sun * 0.5;
}
