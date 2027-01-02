// The straw roof. It is laid on from two sides that meet at the corner. UV.y: metres up the slope. COLOR.g: 0 the one side, 1 the other, between them at the
// corner. COLOR.a: 1 stalks from the side, 0 their cut ends. COLOR.b: how dark the bundle. UV.x: metres along, where the place doesn't tell it
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
#include "part.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ends : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ends_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float deep = 0.9;
varying vec3 own;

void vertex() {
	own = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	turn = UV2.y;
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
	vec3 face = normalize(side);
	vec2 a = vec2(own.x + UV.x, -UV.y) * 0.62;
	vec2 b = vec2(own.z + UV.x + 0.37, -UV.y) * 0.62;
	float torn = texture(skin_n, vec2(own.x - own.z, UV.y) * 0.8).b;
	bool other = COLOR.g + (torn - 0.5) * 0.7 > 0.5;              // the last stalks of the one side lie over the other's
	vec2 uv = other ? b : a;
	vec2 ux = other ? dFdx(b) : dFdx(a);
	vec2 uy = other ? dFdy(b) : dFdy(a);
	vec3 col = textureGrad(skin, uv, ux, uy).rgb;
	vec3 n = textureGrad(skin_n, uv, ux, uy).rgb;
	float cut = step(COLOR.a, 0.5);
	vec2 e = vec2(other ? own.z : own.x, UV.y) * 2.6;
	// at the cut one sees the stalks' ends, and a finger's length of each from below
	vec3 dots = texture(ends, e).rgb;
	col = mix(col, mix(dots * 1.7, col * (0.35 + dots.r * 1.9), 0.55), cut);
	n = mix(n, vec3(mix(vec2(0.5), texture(ends_n, e).rg, 0.5), n.b), cut);
	if (turn + (n.b - 0.5) * 6.0 > done) {
		discard;
	}
	float wide = texture(skin_n, uv * 0.13 + 0.3).b;
	col *= mix(0.64, 1.10, COLOR.b) * (0.58 + 0.75 * n.b);
	float old = clamp(0.35 + wide * 0.6 + face.z * 0.25 + (1.0 - COLOR.b) * 0.3 - 0.35 * cut, 0.0, 1.0);
	float grey = dot(col, vec3(0.36, 0.40, 0.24));
	col = mix(col * vec3(1.08, 0.98, 0.78), vec3(grey) * vec3(1.04, 0.98, 0.86), old * 0.75);      // golden first, grey after two winters
	vec3 v = bumpy(normalize(NORMAL), dFdx(VERTEX), dFdy(VERTEX), ux, uy, n.xy * 2.0 - 1.0, deep);
	col = wetted(col, 0.9);
	NORMAL = v;
	gate = under_crowns(at, CAMERA_POSITION_WORLD);
	ALBEDO = col;
	EMISSION = col * by_day(v, INV_VIEW_MATRIX, COLOR.r);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * leaked(ATTENUATION, gate) * wood_sun;
}
