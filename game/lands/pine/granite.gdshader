// The pine forest's granite wall: like lands/rock.gdshader, but water has drawn dark runs down it, and it is spotted with lichen, grey and rust.
// Corner colour: how open it lies (r), how much moss (g), how much water runs there (b), and how high over the ground it is (a, 0 to 1 is 0 to `tall`).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
#include "res://lands/stuff.gdshaderinc"
uniform float which[3];
uniform vec3 tint[3];
uniform float tall = 120.0;
uniform float planted = 0.0;                                  // 1: one of a crowd, its foot stands on the ground
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the first stuff is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.4;
uniform float flat_ = 0.35;                                   // how much one sees its single faces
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
	vec2 p = side_of(at, way);
	vec3 a = stuff(which[0], p, far, along) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	float wide = textureLod(drifting, p * 0.011 + 0.37, 0.0).r;
	float small = textureLod(drifting, p * 0.052 + 0.11, 0.0).r;
	vec3 col = a * mix(vec3(0.90, 0.95, 1.02), vec3(1.12, 1.00, 0.88), smoothstep(0.35, 0.65, wide));
	float grey = smoothstep(0.50, 0.60, small + bite * 0.5 + 0.14 * (wide - 0.5));                      // lichen, in spots that have run together
	col = mix(col, stuff(which[2], p, far, along) * tint[2], grey * (0.55 - 0.25 * max(way.y, 0.0)));
	float rust = smoothstep(0.63, 0.74, textureLod(drifting, p * vec2(0.075, 0.021) + 0.63, 0.0).r + bite * 0.4);
	col *= mix(vec3(1.0), vec3(1.12, 0.88, 0.68), rust * 0.6);
	float wet = floor(smoothstep(0.30, 0.70, COLOR.b - bite * 0.7) * 3.0 + 0.5) / 3.0;
	col *= mix(vec3(1.0), vec3(0.50, 0.53, 0.58), wet);
	if (COLOR.g > 0.02) {
		vec3 b = stuff(which[1], p, far, along) * tint[1];
		col = mix(col, b, smoothstep(0.46, 0.54, COLOR.g - bite * ragged * min(COLOR.g * 6.0, 1.0)));
	}
	col = mix(col, vec3(0.46), plain);
	float free = sun_free(at + vec3(way.x, 0.0, way.z) * 1.4, up + 0.8);
	float open = COLOR.r;
	col *= from_sky(face) * open + from_sun(face, free * mix(0.45, 1.0, open)) + from_fire(at, face);
	ALBEDO = through_air(col, at, eye);
}
