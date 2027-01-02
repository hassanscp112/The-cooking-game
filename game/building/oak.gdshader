// Hewn oak, and hazel sticks (`hazel` 1). COLOR.g: how much weather has been at it, COLOR.b: how dark, COLOR.a: 0 where it is cut across
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
#include "part.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ends : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ends_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float hazel = 0.0;
uniform float deep = 1.1;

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
	bool across = COLOR.a < 0.5;
	vec3 col = across ? texture(ends, UV).rgb : texture(skin, UV).rgb;
	vec3 n = across ? texture(ends_n, UV).rgb : texture(skin_n, UV).rgb;
	float grey = dot(col, vec3(0.33));
	vec3 fresh = grey * vec3(1.30, 0.98, 0.66);
	vec3 silver = grey * vec3(1.16, 1.12, 1.04);
	float sunny = COLOR.g * (0.65 + 0.35 * face.z);               // the south side goes silver first
	col = mix(fresh, silver, clamp(sunny + (n.b - 0.5) * 0.5, 0.0, 1.0));
	col = mix(col, grey * vec3(0.98, 0.84, 0.60), hazel);
	col *= mix(0.68, 1.25, COLOR.b) * (0.70 + 0.55 * n.b);
	vec3 v = bumpy(normalize(NORMAL), dFdx(VERTEX), dFdy(VERTEX), dFdx(UV), dFdy(UV), n.xy * 2.0 - 1.0, deep);
	vec4 f = foot_of(face, n.b);
	col *= mix(vec3(1.0), vec3(0.62, 0.58, 0.50), f.x * 0.6);
	NORMAL = v;
	gate = under_crowns(at, CAMERA_POSITION_WORLD);
	col = wetted(col, 0.9);
	ALBEDO = col;
	EMISSION = col * by_day(v, INV_VIEW_MATRIX, COLOR.r);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * leaked(ATTENUATION, gate) * wood_sun;
}
