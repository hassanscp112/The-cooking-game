// Leaves, needles, grass and flowers: cards with holes, lit from both sides, moving in the wind.
// Corner colour: how open it lies (r), how much it sways (g), how far up the plant it grows (b).
// Drawn by plant.gdshader (with ink lines) and fine.gdshader (without).
#include "light.gdshaderinc"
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
	float gust = 0.5 + 0.5 * sin(TIME * 0.7 - dot(foot.xz, vec2(0.050, 0.031)));      // the wind comes in waves over the land
	float t = TIME * 1.7 + foot.x * 0.9 + foot.z * 1.3;
	at.xz += (vec2(sin(t + at.y), 0.7 * cos(t * 0.8 + at.x)) * 0.5 + vec2(0.9, 0.45) * gust) * sway * COLOR.g;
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
	float free = sun_free(at, up + 0.35);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0) * lives;
	float open = COLOR.r;
	vec3 sunny = sun_light * mix(vec3(clamp(dot(way, sun_to) * 0.55 + 0.45, 0.0, 1.0)), vec3(1.25, 1.15, 0.55), through * 0.8) * free * mix(0.25, 1.0, open);
	float sky = leafy(at, up);
	col *= from_sky(way) * under_leaves(sky) * open + sunny + from_fire(at, vec3(0.0, 1.0, 0.0));
	ALBEDO = through_leaves(col, at, eye, sky);
#ifdef FINE
	ALPHA = 1.0;
#endif
}
