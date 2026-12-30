// Thin water that falls from the roof: single drops (UV2.x 0) and a small thread that never ends (UV2.x 1).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

#include "../light.gdshaderinc"
#include "cave_light.gdshaderinc"
uniform float level = -1e6;
varying vec3 at;
varying vec3 got;
varying flat vec4 mine;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	mine = INSTANCE_CUSTOM;                                    // after how many seconds (x * 10), how deep it falls (y * 30), which one (z), thread (w)
	vec3 right = normalize(vec3((CAMERA_POSITION_WORLD.z - land_at.z) - foot.z, 0.0, foot.x - (CAMERA_POSITION_WORLD.x - land_at.x)));
	float deep = mine.y * 30.0;
	if (mine.w > 0.5) {
		at = foot + right * VERTEX.x * 0.34 - vec3(0.0, deep * (0.5 - VERTEX.y), 0.0);
	} else {
		float every = mine.x * 10.0;
		float t = fract((TIME) / every + mine.z) * every - (every - sqrt(deep / 4.9));      // it lands when its ring begins (pool.gdshader)
		float fell = 4.9 * t * t;
		float there = step(0.0, t);
		at = foot + right * VERTEX.x * 0.030 * there - vec3(0.0, fell - VERTEX.y * 0.55 * there, 0.0);
	}
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	got = air_light(at);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (at.y < level) {
		discard;
	}
	vec3 light = lit(got, vec3(0.0, 1.0, 0.0)) + sun_light * sun_in(at) * 1.6;
	float a = 0.34;
	if (mine.w > 0.5) {
		float d = UV.y * mine.y * 30.0;
		float fell = sqrt(d + 1.0) * 2.4 - TIME * 4.0;
		float x = UV.x * 2.0 - 1.0;
		float n = textureLod(drifting, vec2(UV.x * 0.4, fell * 0.16), 0.0).r;
		float w = textureLod(drifting, vec2(UV.x * 1.3 + 0.4, fell * 0.42), 0.0).r;
		a = smoothstep(0.42, 0.62, (1.0 - abs(x) * 1.1) * 0.55 + (n - 0.5) * 0.9 + (w - 0.5) * 0.6 + 0.12) * 0.42;
		a = floor(a * 8.0 + 0.5) / 8.0;
	}
	ALBEDO = light * a;
}
