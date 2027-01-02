// Field stones, and the lime between them (`lime` 1). COLOR.g: which of the two stones, COLOR.b: how dark, COLOR.a: luck of its own
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
#include "part.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_2_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lime = 0.0;
uniform float deep = 0.9;

void vertex() {
	VERTEX.y += settles(UV2.x, UV2.y);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	turn = UV2.y;
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
	if (turn > done) {
		discard;
	}
	vec3 face = normalize(side);
	bool two = COLOR.g > 0.5;
	vec3 col = two ? texture(skin_2, UV).rgb : texture(skin, UV).rgb;
	vec3 n = two ? texture(skin_2_n, UV).rgb : texture(skin_n, UV).rgb;
	vec3 own = mix(vec3(0.66, 0.64, 0.62), vec3(1.22, 1.19, 1.12), COLOR.b) * mix(vec3(1.06, 0.99, 0.90), vec3(0.94, 1.0, 1.05), COLOR.a);
	col *= mix(own, vec3(1.0), lime) * (0.72 + 0.5 * n.b);
	vec3 v = bumpy(normalize(NORMAL), dFdx(VERTEX), dFdy(VERTEX), dFdx(UV), dFdy(UV), n.xy * 2.0 - 1.0, deep);
	vec4 m = texture(coat, vec2(at.x + at.z, at.y) / 1.1);
	vec4 f = foot_of(face, mix(m.a, n.b, 0.5));
	col *= mix(vec3(1.0), vec3(0.60, 0.55, 0.47), f.x * 0.75);
	float green = f.y * (1.0 - 0.45 * lime);
	col = mix(wetted(col, 0.8), m.rgb * 0.85, smoothstep(0.35, 0.6, green));
	col = mix(col, col * vec3(0.82, 0.92, 0.66), smoothstep(0.0, 0.4, green) * 0.7);
	NORMAL = v;
	gate = under_crowns(at, CAMERA_POSITION_WORLD);
	ALBEDO = col;
	EMISSION = col * by_day(v, INV_VIEW_MATRIX, COLOR.r);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * leaked(ATTENUATION, gate) * wood_sun;
}
