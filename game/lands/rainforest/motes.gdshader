// What floats in the air round the eye: by day dust and tiny flies that one only sees where the sun falls through the leaves, by night fireflies.
// Those of Borneo's rivers really flash all together, tree by tree. A box that goes along with the eye, as in snow/flakes.gdshader.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float night = 0.0;
uniform float floor_y = 0.0;                                  // the ground under the eye
uniform vec3 box = vec3(22.0, 7.0, 22.0);
varying float bright;
varying flat float fly;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	fly = step(UV2.y, 0.46) * night;
	vec3 size_ = box * mix(1.0, 1.7, fly);
	size_.y = mix(box.y, 4.5, fly);
	vec3 mid = vec3(eye.x + ahead.x * size_.x * 0.42, floor_y + size_.y * 0.5 + 0.2, eye.z + ahead.z * size_.z * 0.42);
	float luck = UV2.x;
	float t = TIME * mix(0.16, 0.30, fly);
	vec3 p = VERTEX * size_ + vec3(sin(t + luck * 40.0), 0.6 * sin(t * 1.3 + luck * 70.0), cos(t * 0.8 + luck * 23.0)) * mix(0.8, 1.3, fly);
	vec3 at = mid + mod(p - mid + size_ * 0.5, size_) - size_ * 0.5;
	float d = distance(at, eye);
	float s = max(0.0045, d * 0.0016);
	float day = sun_free(at, max(at.y - floor_y, 0.0)) * (1.0 - night);
	bright = day;
	if (fly > 0.5) {
		float tree = floor(at.x / 9.0) * 0.37 + floor(at.z / 9.0) * 0.61;
		float beat = fract(TIME * 0.42 + tree * 0.23 + luck * 0.05);
		bright = smoothstep(0.0, 0.06, beat) * smoothstep(0.42, 0.14, beat);
		s = max(0.018, d * 0.0034);
	}
	vec2 e = abs(at.xz - mid.xz) / (size_.xz * 0.5);
	s *= smoothstep(1.0, 0.85, max(e.x, e.y)) * step(0.7, d) * step(0.04, bright) * max(step(UV2.y, 0.75), fly) * max(fly, 1.0 - night);
	VERTEX = at + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * s;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level) {
		discard;
	}
	ALBEDO = mix(sun_light * vec3(0.85, 0.80, 0.55), vec3(0.80, 0.98, 0.38) * (0.35 + 0.65 * bright), fly);
	ALPHA = mix(0.55, 0.95, fly) * bright;
}
