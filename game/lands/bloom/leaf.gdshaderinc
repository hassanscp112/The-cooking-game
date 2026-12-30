// Leaves, blossom, bushes and herbs of the flower hills. Like ../plant.gdshader, but the gusts that run over the grass run through them, too, a card seen from its edge
// is left out (it would be a black spike), and `keeps` says how much of its own colour a pale blossom keeps when the evening light is red.
// Corner colour: how open it lies (r), how much it sways (g).
#include "../light.gdshaderinc"
#include "breeze.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform vec3 other = vec3(1.0);                              // some of a crowd are more like this
uniform float sway = 0.06;
uniform float lives = 1.0;                                    // how much light comes through a leaf
uniform float keeps = 0.0;
uniform float lifts = 0.0;                                    // how much light finds its way into the crown: much in blossom, little under oak leaves
uniform float plain = 0.0;
uniform float thin = 0.16;
varying vec3 at;
varying vec3 way;
varying float up;
varying flat vec3 mine;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = max(at.y - foot.y, 0.0);
	float g = gust(foot.xz);
	float t = TIME * 1.7 + foot.x * 0.9 + foot.z * 1.3;
	at.xz += (vec2(sin(t + at.y), 0.7 * cos(t * 0.8 + at.x)) * (0.35 + 0.5 * g) + breeze.xy * (0.2 + 1.3 * g)) * sway * COLOR.g * (0.4 + breeze.z);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = mix(tint, other, INSTANCE_CUSTOM.x) * (0.86 + 0.28 * INSTANCE_CUSTOM.y);
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.42) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	if (abs(dot(normalize(cross(dFdx(at), dFdy(at))), look)) < thin) {
		discard;
	}
	vec3 col = mix(c.rgb, vec3(0.42), plain) * mine;
	float free = sun_free(at, up + 0.35);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0) * lives;
	float open = mix(COLOR.r, 1.0, lifts);
	vec3 sunny = sun_light * mix(vec3(clamp(dot(way, sun_to) * 0.55 + 0.45, 0.0, 1.0)), vec3(1.25, 1.15, 0.55), through * 0.8) * free * mix(0.25, 1.0, open);
	vec3 light = from_sky(way) * open + sunny + from_fire(at, vec3(0.0, 1.0, 0.0));
	light = mix(light, vec3(dot(light, vec3(0.3, 0.59, 0.11))), keeps);
	ALBEDO = through_air(col * light, at, eye);
#ifdef AFTER_INK
	ALPHA = 1.0;
#endif
}
