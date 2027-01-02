// Rain. Where the roof is open it falls in streaks; under the crowns nothing at first, then fewer and heavier drops, and they go on falling long after it.
// A third of the quads are the short gleams where a drop strikes. Each quad turns to the eye.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "light.gdshaderinc"
const vec3 BOX = vec3(18.0, 11.0, 18.0);
varying float show;
varying float splash;

void vertex() {
	vec4 me = INSTANCE_CUSTOM;
	vec3 eye = CAMERA_POSITION_WORLD;
	splash = step(0.66, fract(me.w * 97.0));
	float raining = wood_wet.y;
	float rank = fract(me.w * 7.0 + me.x);
	if (max(raining, wood_drops.y) < 0.01) {
		POSITION = vec4(0.0, 0.0, 9.0, 1.0);
	} else {
		float speed = mix(7.0, 9.5, me.y);
		float t = splash > 0.5 ? wood_wet.w * 3.1 + me.y * 17.0 : wood_wet.w * speed / BOX.y + me.y * 17.0;
		vec3 cell = vec3(me.x, 1.0 - fract(t), me.z) * BOX;
		cell.xz += fract(sin(floor(t) * vec2(12.99, 78.23) + me.xz * 91.0) * 43758.5) * BOX.xz;      // never twice down the same way
		vec3 at = vec3(eye.x + mod(cell.x - eye.x, BOX.x) - BOX.x * 0.5, eye.y - 3.0 + cell.y, eye.z + mod(cell.z - eye.z, BOX.z) - BOX.z * 0.5);
		float open = smoothstep(0.45, 0.85, textureLod(spot, in_spot(at.xz), 0.0).r);
		float under = max(wood_drops.x * 0.42, wood_drops.y * 0.035);      // through the leaves: less of it, later, and long after
		float much = max(mix(under, raining, open), under * 0.6);
		float away = length(at.xz - eye.xz);
		vec3 beside = normalize(vec3(at.z - eye.z, 0.0, eye.x - at.x) + vec3(1e-4));
		float dot_ = 0.0017 * away;                            // never thinner than a fine dot
		if (splash > 0.5) {
			vec2 bed = bed_at(at.xz);
			float age = fract(t);
			at.y = max(bed.r, bed.r - bed.g) + 0.012;
			float wide = 0.012 + 0.050 * age + dot_;
			at += beside * VERTEX.x * wide + vec3(0.0, (VERTEX.y + 0.5) * (0.006 + dot_) + 0.05 * sin(min(age * 6.0, 3.14)) * step(0.5, me.y), 0.0);      // and one in two throws a drop up again
			show = step(rank, much) * step(age, 0.5) * (1.0 - age * 1.6) * smoothstep(11.0, 7.0, away);
		} else {
			float streak = mix(0.14, mix(0.30, 0.55, raining), open);
			at.xz += wood_gust.xy * (cell.y / BOX.y) * 0.5 * wood_wet.z * raining * -1.0;
			at += beside * VERTEX.x * (mix(0.0032, 0.0020, open) + dot_) + vec3(0.0, VERTEX.y * streak, 0.0);
			show = step(rank, much) * smoothstep(0.5, 1.4, away) * mix(1.0, 0.75, raining * open);
		}
		POSITION = show > 0.01 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0) : vec4(0.0, 0.0, 9.0, 1.0);
	}
}

void fragment() {
	ALBEDO = shown(wood_up * vec3(0.52, 0.57, 0.58) + wood_sun * 0.05);
	float a = splash > 0.5 ? 0.8 : 1.0 - abs(UV.y * 2.0 - 1.0);
	ALPHA = show * 0.62 * a;
}
