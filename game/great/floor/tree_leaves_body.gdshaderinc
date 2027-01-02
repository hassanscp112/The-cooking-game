#include "tree.gdshaderinc"
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform float thick = 1.0;                                    // under 1: less light comes through
varying vec3 at;
varying vec3 face;
varying flat float luck;
varying float glow_;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	at = foot + v + blown(foot, v, COLOR.a, COLOR.g);
	face = mat3(MODEL_MATRIX) * NORMAL;
	luck = COLOR.b;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	level_ = level_of(foot, INSTANCE_CUSTOM, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
#ifndef SHADOW_PASS
	if (elsewhere(FRAGCOORD.xy, level_) || before_eye(FRAGCOORD.xy, at, CAMERA_POSITION_WORLD)) {
		discard;
	}
#endif
	vec4 c = texture(leaves, UV, -1.0);
	vec2 wide = fwidth(UV) * vec2(textureSize(leaves, 0));
	float tree = fract(level_.z * 0.137);
	if (wood_year.y > 0.005 && fallen(tree, luck)) {
		discard;
	}
	if (c.a * (1.0 + max(log2(max(wide.x, wide.y)), 0.0) * 0.07) < 0.45) {
		discard;
	}
#ifdef AFTER_INK
	ALPHA = 1.0;
#endif
	vec3 col = c.rgb * vec3(0.72, 0.66, 0.70) * (0.84 + 0.32 * fract(luck * 7.3));
	col = by_dark(autumn(mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.72), tree, fract(luck * 3.1)));
	vec3 n = normalize(face);
	float open = spot_at(at.xz).r;
	float lit = mix(0.42, 1.0, smoothstep(0.18, 0.75, open)) * mix(1.0, 1.15, smoothstep(8.0, 24.0, at.y - bed_at(at.xz).r));      // under a closed roof little is left
	float see = clamp(dot(normalize(at - CAMERA_POSITION_WORLD), wood_sun_to), 0.0, 1.0);
	ALBEDO = col;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	float sunny = clouded(at);
	glow_ = lit * sunny;
	EMISSION = col * from_sky(n, 0.35 + 0.65 * COLOR.r) * lit + col * lit * vec3(0.80, 0.84, 0.56) * thick * (wood_up * 0.34 + wood_sun * sunny * (0.08 + 0.20 * see * see) * (0.25 + 0.75 * COLOR.r));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += vec3(max(dot(NORMAL, LIGHT), 0.0)) * mix(0.65, 1.0, ATTENUATION) * wood_sun * 0.42 * glow_;
}
