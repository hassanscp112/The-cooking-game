// What lies under the water, seen through it: a hull below its line, a whale, fish. It is drawn after the sheet of the water and only on top of it (the sheet leaves a 1 in the stencil, whatever stands out of it a 2).
// The further the light has gone through water, the less there is of it, red first. COLOR as in afloat.gdshader.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled;
stencil_mode read, compare_equal, 1;

#include "../light.gdshaderinc"
uniform sampler2D stuff : filter_nearest_mipmap, repeat_enable, hint_default_white;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 tint = vec3(1.0);
uniform vec3 swallows = vec3(0.34, 0.120, 0.085);             // how much of red, green and blue goes lost in a metre
uniform float hides = 0.085;                                  // and how much the water's own colour lies over it
uniform float clock = 0.0;
uniform float level = 0.0;                                    // the water stands there about so high (the middle of it)
uniform float glimmer = 0.0;                                  // at night whatever moves in the sea lights it up
uniform float moves = 0.0;                                    // 0 to 1: how much it does
uniform float wags = 0.0;                                     // a fish: to the sides, a whale: up and down (below 0)
uniform float arch = 0.0;                                     // see afloat.gdshader
uniform float beats = 7.0;
varying vec3 at;
varying vec3 face;
varying vec3 seen;                                            // where it is shown, from the eye (VERTEX is no help in fragment(): the engine turns it once more)
varying float trail;                                          // 0 the body, over 0 the light it leaves behind

void vertex() {
	vec3 v = VERTEX;
	trail = UV2.x;
	if (wags > 0.0) {
		float ph = clock * beats * (0.8 + 0.4 * INSTANCE_CUSTOM.x) + INSTANCE_CUSTOM.y * 6.3;
		v.z += sin(ph + v.x * 5.0) * wags * clamp(0.3 - v.x * 1.6, 0.05, 1.0);
	} else if (wags < 0.0) {
		float back = clamp((-2.0 - v.x) / 7.5, 0.0, 1.4);
		v.y += (arch - wags * sin(clock * 1.5 + v.x * 0.16)) * back * back;
		v.x += arch * back * back * 0.28;
	}
	at = (homely(MODEL_MATRIX) * vec4(v, 1.0)).xyz;
	float d = max(level - at.y, 0.0);
	at.xz += vec2(sin(clock * 1.9 + at.z * 1.3 + d), cos(clock * 1.6 + at.x * 1.1)) * 0.035 * min(d, 2.0);      // the water between makes it swim a little
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 shown = at;
	shown.y = level - d * 0.76;                               // things under water look nearer than they are
	if (at.y > level) {
		shown.y = at.y;
	}
	seen = (VIEW_MATRIX * vec4(shown + land_at, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	float z = textureLod(scene_depth, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z = z * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float top_ = length(v.xyz / v.w);
	float here = length(seen);
	float through_ = here - top_;
	if (through_ < 0.0) {
		discard;
	}
	vec3 look = normalize(at - eye);
	float graze = pow(1.0 - max(-look.y, 0.0), 4.0);
	float sunk = max(level - at.y, 0.0);
	float way = through_ + sunk * 0.7;
	vec3 left = exp(-swallows * way);
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) * (0.35 + 0.65 * max(face.y, 0.0)) + from_sun(vec3(0.0, 1.0, 0.0), 1.0) * (0.25 + 0.75 * max(face.y, 0.0));
	float net = textureLod(drifting, at.xz * 0.11 + clock * 0.02, 0.0).r + textureLod(drifting, at.xz * 0.13 - clock * 0.017, 0.0).r;
	light *= 1.0 + 0.9 * smoothstep(0.10, 0.0, abs(net - 1.0)) * max(face.y, 0.0) * exp(-sunk * 0.2);      // the sun's net of light lies on its back
	vec3 col = texture(stuff, UV).rgb * tint * light * left + from_fire(at, vec3(0.0, 1.0, 0.0)) * tint * left * 0.42;
	float a = exp(-hides * through_) * (1.0 - graze);
	float rim = 1.0 - abs(dot(face, look));
	vec3 fire = vec3(0.05, 0.50, 0.62) * glimmer * moves;
	if (trail > 0.0) {
		float on = (1.0 - trail) * (1.0 - trail) * step(0.22 + 0.5 * trail, rnd(floor(vec2(at.x + at.z, at.z - at.x) * 14.0)));
		col = fire * 1.3;
		a *= on * step(0.02, glimmer * moves);
	} else {
		col += fire * (0.20 + 1.1 * rim * rim);
		a = mix(a, a * 0.9, glimmer);
	}
	ALBEDO = col;
	ALPHA = clamp(floor(a * 8.0 + 0.5) / 8.0, 0.0, 1.0);
}
