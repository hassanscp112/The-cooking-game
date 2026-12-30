// Walls and pillars of the canyon, and what has fallen from them (fallen 1: a block carries its own piece of the stack with it, turned the way it lies).
// Corner colour: how open it lies (r), how high over the ground (a, 0 to 1 is 0 to `tall`).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "layers.gdshaderinc"
uniform float level = -1e6;
uniform float tall = 120.0;
uniform float fallen = 0.0;
uniform float flat_ = 0.30;                                  // how much one sees its single faces
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying float own_;
varying flat vec4 mine;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	mine = INSTANCE_CUSTOM;
	up = fallen > 0.5 ? max(at.y - (MODEL_MATRIX[3].y - land_at.y), 0.0) : COLOR.a * tall;
	own_ = 0.0;
	if (fallen > 0.5) {
		vec3 lean = normalize(vec3(sin(mine.x * 40.0) * 0.8, 1.0, cos(mine.x * 57.0) * 0.8));
		own_ = 8.0 + mine.y * 60.0 + dot(VERTEX, lean) * length(MODEL_MATRIX[1].xyz);
	}
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 cut = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cut = mat3(INV_VIEW_MATRIX) * cut;
	cut *= sign(dot(cut, way) + 1e-5);
	vec3 face = normalize(mix(way, cut, flat_));
	vec2 p = side_of(at + mine.x * 31.0 * fallen, mix(way, cut, 0.75));      // by the face itself: at a lip the corners look aside while the face lies flat
	vec3 col = rock_colour(fallen > 0.5 ? own_ : layer_at(at), p, far, face.y, 1.0 - 0.7 * fallen);
	col = wet(mix(col, vec3(0.46), plain), face, COLOR.r);
	if (full > 0.02 && fallen < 0.5) {
		vec4 w = water_over(at, face);
		col = mix(col, w.rgb, w.a);
	}
	float free = sun_free(at + vec3(way.x, 0.0, way.z) * mix(1.4, 0.25, fallen), up + mix(0.8, 0.4, fallen));
	float open = COLOR.r;
	col *= from_sky(face) * open + from_wall(at, face, open) * (1.0 - free) + from_sun(face, free * mix(0.45, 1.0, open)) + from_fire(at, face);
	ALBEDO = through_air(col, at, eye);
}
