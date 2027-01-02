// The world is drawn as if it were round: what lies d metres away is drawn d * d / 2R lower. Only the picture is bent. The ground, the hands, everything that
// falls and everything friends send each other stay flat, so nothing in the game has to know of it.
// A vertex shader ends with:   VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
// MAIN_CAM..., not CAMERA_POSITION_WORLD: when shadows are drawn the latter is the sun's own eye, and the shade would be bent round another place.
#ifndef PLANET
#define PLANET
global uniform float world_bent;                                 // 1 / 2R, 0: flat

float drop(vec2 to) {
	return dot(to, to) * world_bent;
}

/// for models whose axes stand square on each other, whatever their size along each
vec3 on_planet(vec3 v, mat4 m, vec3 eye) {
	float low = drop((m * vec4(v, 1.0)).xz - eye.xz);
	return v - low * vec3(m[0].y / dot(m[0].xyz, m[0].xyz), m[1].y / dot(m[1].xyz, m[1].xyz), m[2].y / dot(m[2].xyz, m[2].xyz));
}

global uniform sampler2D world_noise : filter_nearest, repeat_enable;      // in which order dots come, 64 x 64 (Globe.noise): evenly and never in rows. A table of 4 x 4 shows as a grid

/// a thing that comes or goes does it in whole dots: `much` of them are there. Whoever takes its place asks with `other` and gets just those that are left
bool dotted(vec2 at, float much, bool other) {
	bool in_ = (texelFetch(world_noise, ivec2(at) & ivec2(63), 0).r * 255.0 + 0.5) / 256.0 < much;
	return in_ == other;
}
#endif
