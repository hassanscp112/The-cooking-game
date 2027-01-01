// What stands in the water, upside down in it: the same shape once more, drawn only where there is water (stencil 1), broken by the ripples. Calm water mirrors it, rough water does not.
shader_type spatial;
render_mode unshaded, blend_mix, cull_front, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled;
stencil_mode read, compare_equal, 1;

#include "../light.gdshaderinc"
uniform sampler2D stuff : filter_nearest_mipmap, repeat_enable, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform vec3 lamp = vec3(0.0);
uniform float clock = 0.0;
uniform float level = 0.0;
uniform float calm = 1.0;
varying vec3 at;
varying vec3 face;
varying float over;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
	over = at.y - level;
	VERTEX = (VIEW_MATRIX * vec4(vec3(at.x, level - over, at.z) + land_at, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	if (over < 0.0) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	vec3 low = vec3(at.x, level - over, at.z);
	vec3 look = normalize(low - eye);
	vec3 hit = eye + look * (eye.y - level) / max(-look.y, 0.02);      // where on the water one sees it
	float n = textureLod(drifting, hit.xz * vec2(0.31, 0.37) + clock * 0.05, 0.0).r * 0.6 + textureLod(drifting, hit.xz * 0.83 - clock * 0.07, 0.0).r * 0.4;
	float torn = smoothstep(0.25, 0.75, n + 0.10 - (1.0 - calm) * 0.7 - over * 0.10);
	float graze = pow(1.0 - max(-look.y, 0.0), 3.0);
	vec3 col = texture(stuff, UV).rgb * tint * (from_sky(face) * COLOR.r + from_sun(face, 1.0) * 0.8 + from_fire(at, face)) * 0.8;
	if (COLOR.a > 0.25 && COLOR.a < 0.75) {
		col = max(lamp, vec3(0.05));
	}
	ALBEDO = col;
	ALPHA = clamp(floor(torn * (0.12 + 0.85 * graze) * calm * 6.0 + 0.5) / 6.0, 0.0, 0.9);
}
