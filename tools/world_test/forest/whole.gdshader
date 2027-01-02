shader_type spatial;
render_mode fog_disabled, specular_disabled, cull_disabled;
#include "res://tests/globe/world.gdshaderinc"
#include "stuff.gdshaderinc"
// The near trees of the deep wood, with the game's own shapes: fine ones up to `fine`, plainer ones up to `full`, and then their pictures (card.gdshader).
uniform float clock = 0.0;
uniform float fine = 22.0;
uniform float full = 90.0;
uniform float step_ = 0.0;                                     // 0: the fine shape, 1: the plainer one, 2: only for the shade, 3: a fern
varying vec3 flat_at;
varying flat vec2 parts;                                       // how much of it is there at its near end, and at its far one
varying flat vec3 luck_;
varying float up;
varying vec3 corner;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float d = away(foot.xz);
	float to_plain = 1.0 - goes(fine * 0.75, fine, d);
	parts = step_ < 0.5 ? vec2(1.0, to_plain) : step_ < 1.5 ? vec2(1.0 - to_plain, 1.0 - goes(full * 0.75, full, d)) : step_ < 2.5 ? vec2(1.0) : vec2(1.0, 1.0 - goes(24.0, 34.0, d));
	luck_ = INSTANCE_CUSTOM.xyz;
	corner = COLOR.rgb;
	flat_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = flat_at.y - foot.y;
	float t = clock * 1.5 + foot.x * 0.9 + foot.z * 1.3;
	vec2 blown = vec2(sin(t + flat_at.y), 0.7 * cos(t * 0.8 + flat_at.x)) * 0.05 * corner.g;
	flat_at.xz += blown;
	VERTEX += (vec4(blown.x, 0.0, blown.y, 0.0) * MODEL_MATRIX).xyz / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
	vec2 at = FRAGCOORD.xy + floor(luck_.xy * 64.0);
	if (!dotted(at, parts.y, true) || parts.x < 1.0 && !dotted(at, 1.0 - parts.x, false)) {
		discard;
	}
	if (step_ > 1.5 && step_ < 2.5) {                                         // gaps in the crowns, the same for all leaves on one way to the sun: so here and there it comes down to the ground
		vec2 down = flat_at.xz - sun_way.xz / max(sun_way.y, 0.1) * flat_at.y;
		if (textureLod(high_c, zero_in_c * 9.0 + down / WIDE.z * 9.0, 2.0).g + 0.5 * textureLod(high_c, zero_in_c * 31.0 + down / WIDE.z * 31.0, 1.0).g > 0.22) {
			discard;
		}
	}
	vec4 c = stuff(UV, luck_.z * 7.0);
	if (c.a < 0.42) {
		discard;
	}
	ALBEDO = as_written(clamp(c.rgb * shady(up) * (1.0 + (luck_.z - 0.5) * 0.5), 0.0, 1.0));
	NORMAL = FRONT_FACING == (dot(NORMAL, VIEW) > 0.0) || leaves ? NORMAL : -NORMAL;
	ROUGHNESS = 1.0;
	vec3 way = normalize(flat_at - CAMERA_POSITION_WORLD);
	FOG = vec4(as_written(sky_colour(vec3(way.x, 0.0, way.z))), hazy(CAMERA_POSITION_WORLD, flat_at));
}

void light() {
	float way_ = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (leaves ? clamp(way_ * 0.65 + 0.35, 0.0, 1.0) : max(way_, 0.0)) * ATTENUATION * LIGHT_COLOR / PI;
}
