// Cliffs, towers, boulders, trunks, snow on trees: closed shapes that wear up to three stuffs.
// Corner colour: how open it lies (r), how much of the second (g) and third stuff (b), and how high over the ground it is where the shape stands still (a, 0 to 1 is 0 to `tall`).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "light.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
#include "stuff.gdshaderinc"
uniform float which[3];
uniform vec3 tint[3];
uniform float tall = 120.0;
uniform float planted = 0.0;                                  // 1: one of a crowd, its foot stands on the ground
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the first stuff is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.4;
uniform float layered = 0.0;                                  // how clearly its layers show, one over the other
uniform float flat_ = 0.35;                                   // how much one sees its single faces
uniform float wrapped = 0.0;                                  // 1: the tile goes round it by UV (bark), 0: it is laid on from outside
uniform float sparkle = 0.0;
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying flat vec4 mine;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = planted > 0.5 ? max(at.y - (MODEL_MATRIX[3].y - land_at.y), 0.0) : COLOR.a * tall;
	mine = INSTANCE_CUSTOM;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 cut = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cut = mat3(INV_VIEW_MATRIX) * cut;
	cut *= sign(dot(cut, way) + 1e-5);
	vec3 face = normalize(mix(way, cut, flat_));
	float along = max(dot(-look, face), 0.05);
	vec2 p = wrapped > 0.5 ? UV * 2.0 : side_of(at + mine.x * 31.0, way);
	vec3 a = stuff(which[0], p, far, along) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec3 col = a;
	if (COLOR.g > 0.02) {
		vec3 b = stuff(which[1], side_of(at + mine.x * 17.0, way), far, along) * tint[1];
		col = mix(col, b, smoothstep(0.46, 0.54, COLOR.g - bite * ragged * min(COLOR.g * 6.0, 1.0)));
	}
	if (layered > 0.0) {                                       // a pale and a dark band, never two of the same height
		float y = at.y + textureLod(drifting, at.xz * 0.006, 0.0).r * 7.0;
		float b = textureLod(drifting, vec2(y * 0.021, 0.31), 0.0).r + 0.6 * textureLod(drifting, vec2(y * 0.083, 0.77), 0.0).r;
		col *= 1.0 + layered * (floor((b - 0.78) * 9.0) / 9.0) * (1.0 - COLOR.g);
	}
	if (COLOR.b > 0.02) {
		vec3 b = stuff(which[2], at.xz, far, along) * tint[2];
		col = mix(col, b, smoothstep(0.46, 0.54, COLOR.b - bite * ragged * min(COLOR.b * 6.0, 1.0)));
	}
	col = mix(col, vec3(0.46), plain) * (0.86 + 0.28 * mine.y * planted + 0.14 * (1.0 - planted));
	float free = sun_free(at + vec3(way.x, 0.0, way.z) * mix(1.4, 0.25, planted), up + mix(0.8, 0.4, planted));
	float open = COLOR.r;
	float sky = leafy(at, up);
	col *= from_sky(face) * under_leaves(sky) * open + from_sun(face, free * mix(0.45, 1.0, open)) + from_fire(at, face);
	if (sparkle > 0.0 && far < 30.0) {
		vec3 c = floor(at * exp2(floor(log2(420.0 / far))));
		vec3 lean = normalize(way + vec3(rnd(c.xz + c.y) - 0.5, rnd(c.xy + 23.0) - 0.5, rnd(c.yz + 41.0) - 0.5) * 0.9);
		col += sun_light * step(0.55, pow(max(dot(reflect(look, lean), sun_to), 0.0), 60.0)) * sparkle * free * smoothstep(30.0, 9.0, far) * step(0.86, rnd(c.xz + 7.0 + c.y));
	}
	ALBEDO = through_leaves(col, at, eye, sky);
}
