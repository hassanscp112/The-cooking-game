// Closed shapes that stand or lie by the river: rafts, the floor of the bridge, stones, steps, trunks, stone that hangs from a roof.
// lands/rock.gdshader with the light of the lanterns. Corner colour: how open it lies (r), how much of the second (g) and third stuff (b).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/towers/lamps.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
#include "res://lands/stuff.gdshaderinc"
uniform float which[3];
uniform vec3 tint[3];
uniform float tall = 120.0;
uniform float planted = 0.0;                                  // 1: one of a crowd, its foot stands on the ground
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the first stuff is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.4;
uniform float under = 0.0;                                    // 1: it hangs under a roof of rock: hardly any sky, no sun, only what comes in by the windows
uniform float soaked = 0.0;                                   // how much the river wets it: up to a hand over the water
uniform float wet = 0.0;
uniform float flat_ = 0.35;                                   // how much one sees its single faces
uniform float wrapped = 0.0;                                  // 1: the tile goes round it by UV (bark), 0: it is laid on from outside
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
	if (COLOR.b > 0.02) {
		vec3 b = stuff(which[2], at.xz, far, along) * tint[2];
		col = mix(col, b, smoothstep(0.46, 0.54, COLOR.b - bite * ragged * min(COLOR.b * 6.0, 1.0)));
	}
	col = mix(col, vec3(0.46), plain) * (0.86 + 0.28 * mine.y * planted + 0.14 * (1.0 - planted));
	col *= mix(1.0, 0.62, max(soaked * smoothstep(0.42, 0.12, at.y), 0.5 * wet));
	float free = under > 0.0 ? 0.0 : sun_free(at + vec3(way.x, 0.0, way.z) * mix(1.4, 0.25, planted), up + mix(0.8, 0.4, planted));
	float open = mix(COLOR.r, 0.95, under * 0.55);
	col *= from_sky(face) * open + from_sun(face, free * mix(0.45, 1.0, open)) + from_fire(at, face) + from_lamps(at, face);
	ALBEDO = through_air(col, at, eye);
}
