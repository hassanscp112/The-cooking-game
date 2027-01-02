// After a shower the sun comes back and the ground smokes where it strikes: thin wisps that lie low and wide, to the knee and no higher.
// Never upright and never man-high: that stands between the trunks like a ghost.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "light.gdshaderinc"
const float BOX = 34.0;
varying float show;
varying float age_;
varying vec2 own;

void vertex() {
	vec4 me = INSTANCE_CUSTOM;
	vec3 eye = CAMERA_POSITION_WORLD;
	float t = wood_wet.w / mix(5.0, 9.0, me.y) + me.z * 17.0;
	float one = floor(t);
	age_ = fract(t);
	vec2 cell = fract(sin(one * vec2(12.99, 78.23) + me.xz * 91.0) * 43758.5) * BOX;
	vec3 at = vec3(eye.x + mod(cell.x - eye.x, BOX) - BOX * 0.5, 0.0, eye.z + mod(cell.y - eye.z, BOX) - BOX * 0.5);
	at.y = bed_at(at.xz).r;
	float away = length(at.xz - eye.xz);
	show = wood_drops.z * (0.22 + 0.78 * sun_through(at)) * clouded(at) * smoothstep(1.5, 4.0, away) * smoothstep(BOX * 0.5, BOX * 0.36, away) * sin(age_ * 3.14159);
	own = me.xz;
	if (show < 0.02) {
		POSITION = vec4(0.0, 0.0, 9.0, 1.0);
	} else {
		at.xz += wood_gust.xy * age_ * (0.3 + 2.0 * wood_wet.z);
		vec3 beside = normalize(vec3(at.z - eye.z, 0.0, eye.x - at.x) + vec3(1e-4));
		float wide = mix(2.2, 4.4, me.x) * (0.7 + 0.5 * age_);
		at += beside * VERTEX.x * wide + vec3(0.0, (VERTEX.y + 0.40) * mix(0.55, 0.95, me.z) * (0.5 + 0.7 * age_) + age_ * 0.15, 0.0);
		float towards = 0.35 + 1.1 * pow(max(dot(normalize(at - eye), wood_sun_to), 0.0), 3.0);
		show *= towards;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	}
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float soft = max(1.0 - dot(q, q), 0.0);
	float torn = textureLod(gaps, vec2(UV.x * 0.34, UV.y * 0.10 + age_ * 0.06) + own * 7.0, 1.0).g;
	ALBEDO = shown(wood_sun * vec3(0.95, 1.0, 1.05) * 0.030 + wood_up * 0.010) * min(show * 2.4, 1.0) * soft * smoothstep(0.25, 0.65, torn) * 0.42;
}
