// Clay thrown on woven sticks, and the white lime washed over it. COLOR.g: how far to the next wood (0 to 1 is 0 to 20 cm), COLOR.b: luck of this panel,
// COLOR.a: how much of the lime is on it. UV runs in metres, UV.y up
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
#include "part.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // clay
uniform sampler2D skin_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wash : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wash_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float deep = 0.38;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	turn = UV2.y;
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
	vec3 face = normalize(side);
	vec3 c = texture(skin, UV * 0.55).rgb;
	vec3 cn = texture(skin_n, UV * 0.55).rgb;
	vec3 w = texture(wash, UV * 0.52).rgb;
	vec3 wn = texture(wash_n, UV * 0.52).rgb;
	if (turn + (cn.b - 0.5) * 9.0 > done) {
		discard;
	}
	float wide = texture(wash_n, UV * 0.11 + COLOR.b).b;           // slow clouds
	float near_wood = COLOR.g * 0.2;
	float worn = smoothstep(0.035, 0.0, near_wood) * 0.30 + (1.0 - wn.b) * 0.42 + (0.5 - wide) * 0.45;
	vec4 f = foot_of(face, mix(wn.b, wide, 0.5));
	worn += f.x * 0.35;
	float washed = step(0.02, COLOR.a) * smoothstep(0.80, 0.66, worn + (1.0 - COLOR.a) * 0.9);
	vec3 clay = c * mix(vec3(0.84, 0.82, 0.80), vec3(1.16, 1.14, 1.10), wide);
	vec3 lime = w * mix(vec3(0.80, 0.78, 0.73), vec3(1.04, 1.03, 1.0), wide * 0.6 + wn.b * 0.4);
	lime = mix(lime, lime * vec3(0.90, 0.84, 0.73), smoothstep(0.34, 0.70, worn));      // thin: the clay looks through
	vec3 col = mix(clay, lime, washed);
	vec2 n = mix(cn.xy, wn.xy, washed) * 2.0 - 1.0;
	col *= mix(0.42, 1.0, smoothstep(0.001, 0.010, near_wood + (cn.b - 0.5) * 0.006));      // it shrinks when it dries and leaves a fine crack at the wood
	col *= mix(0.86, 1.0, smoothstep(0.0, 0.05, near_wood));
	col *= mix(vec3(1.0), vec3(0.66, 0.57, 0.45), f.x * 0.8);
	vec4 m = texture(coat, vec2(at.x + at.z, at.y) / 1.1);
	col = mix(col, col * vec3(0.74, 0.84, 0.56), smoothstep(0.05, 0.6, f.y) * 0.8);
	vec3 v = bumpy(normalize(NORMAL), dFdx(VERTEX), dFdy(VERTEX), dFdx(UV), dFdy(UV), n, deep);
	col = wetted(col, 0.7);
	NORMAL = v;
	gate = under_crowns(at, CAMERA_POSITION_WORLD);
	ALBEDO = col;
	EMISSION = col * by_day(v, INV_VIEW_MATRIX, COLOR.r);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * leaked(ATTENUATION, gate) * wood_sun;
}
