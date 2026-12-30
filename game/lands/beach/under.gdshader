// Sea grass and branching corals: lands/plant.gdshader under water. The swell rocks them to and fro.
// Corner colour: how open it lies (r), how much it sways (g), how far up the plant it grows (b).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "coast.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform vec3 other = vec3(1.0);                              // some of a crowd are more like this
uniform float sway = 0.06;
uniform float lives = 1.0;                                    // how much light comes through a leaf
uniform float gone = 1e6;                                     // from here on it is not drawn: it sinks into the ground before
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying flat vec3 mine;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = max(at.y - foot.y, 0.0);
	float t = TIME * 6.2831853 / period + dot(foot.xz, vec2(0.21, 0.13));
	at.xz += (vec2(sin(t), 0.35 * sin(t * 0.7 + 1.0)) + 0.25 * vec2(sin(TIME * 1.9 + foot.z * 2.0 + up * 4.0), 0.0)) * sway * COLOR.g;
	float ends = gone * (0.72 + 0.28 * fract(INSTANCE_CUSTOM.y * 7.31));      // each at its own distance and quickly: a tuft that is half sunk is only a few dots, and those may look like a cross
	float sinks = smoothstep(ends - 1.2, ends, distance(foot, (CAMERA_POSITION_WORLD - land_at)));
	at.y -= (up + 4.0 * step(0.45, sinks)) * sinks;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = mix(tint, other, INSTANCE_CUSTOM.x) * (0.80 + 0.40 * INSTANCE_CUSTOM.y);
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec4 c = texture(sheet, UV);
	if (c.a < 0.42) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	vec3 col = mix(c.rgb, vec3(0.42), plain) * mine;
	float free = sun_free(at, 0.6);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0) * lives;
	float open = COLOR.r;
	vec3 sunny = sun_light * mix(vec3(clamp(dot(way, sun_to) * 0.55 + 0.45, 0.0, 1.0)), vec3(1.25, 1.15, 0.55), through * 0.8) * free * mix(0.25, 1.0, open);
	col *= from_sky(vec3(0.0, 1.0, 0.0)) * open + sunny * (0.85 + dance(at.xz, max(-at.y, 0.05)) * 1.3);
	col = in_water(col, max(-at.y, 0.0), look, 0.0, from_sky(vec3(0.0, 1.0, 0.0)) + from_sun(vec3(0.0, 1.0, 0.0), free));
	ALBEDO = through_air(col, at, eye);
}
