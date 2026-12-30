// A shaft of light under a hole in the leaves: damp air that the sun shines through. Two triangles that lie along the way of the light and turn to the eye.
// It hangs under the hole that `hole` in light.gdshaderinc puts its fleck of sun on the ground for, so both always fit. Lucky numbers: how wide (x, 0 to 1 is 0 to 5 m), which piece of the noise (y).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float much = 1.0;
varying vec3 at;
varying flat vec2 mine;
varying flat float lit;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = vec3(sun_to.xz / max(sun_to.y, 0.24), 1.0).xzy;      // for every metre up
	float high = roof_is.y;
	vec3 hole_ = foot + vec3(0.0, high, 0.0);
	float wide = INSTANCE_CUSTOM.x * 5.0;
	vec3 p = hole_ - to * high * (1.0 - UV.y) * 1.04;
	vec3 side = cross(normalize(to), normalize((CAMERA_POSITION_WORLD - land_at) - mix(hole_ - to * high, hole_, 0.4)));
	at = p + normalize(side) * UV.x * wide;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = INSTANCE_CUSTOM.xy;
	lit = sun_free(hole_, high * 1.3) * smoothstep(0.03, 0.20, sun_to.y);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level) {
		discard;
	}
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float x = UV.x;
	float t = TIME * 0.006;
	float ray = textureLod(drifting, vec2(x * 0.16 * (0.4 + mine.x) + mine.y * 7.0 + t, UV.y * 0.03 + t), 0.0).r * 0.6 + textureLod(drifting, vec2(x * 0.55 * (0.4 + mine.x) + mine.y * 3.0 - t * 2.0, UV.y * 0.05), 0.0).r * 0.4;
	float smoke = textureLod(drifting, at.xz * 0.035 + vec2(at.y * 0.05 - TIME * 0.010, TIME * 0.006), 0.0).r;
	float a = smoothstep(1.0, 0.35, abs(x)) * smoothstep(0.34, 0.66, ray) * (0.45 + 1.1 * smoke);
	a *= smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.72, UV.y);
	a *= smoothstep(1.2, 7.0, far) * exp(-far / 95.0);
	a *= 0.45 + 1.25 * pow(max(dot(look, sun_to) * 0.5 + 0.5, 0.0), 3.0);      // brightest towards the sun
	a *= lit * much;
	a = floor(a * 22.0 + rnd(floor(FRAGCOORD.xy)) * 0.9) / 22.0;
	if (a <= 0.0) {
		discard;
	}
	ALBEDO = sun_light * vec3(1.0, 0.96, 0.76) * a * 0.42;
}
