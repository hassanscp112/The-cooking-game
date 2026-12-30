// A giant cactus: ribs with cushions of golden needles along them, grey cork at an old one's foot. Low sun behind it lights the needles up all round it.
// Corner colour: how open it lies (r; the valleys between the ribs are dark), cork (g), golden (b). UV: which rib, metres up.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
uniform float level = -1e6;
uniform float which[2];
uniform vec3 tint[2];
uniform vec2 usual = vec2(0.42, 0.10);
uniform vec3 gold = vec3(0.86, 0.66, 0.36);
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying flat vec2 mine;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = max(at.y - (MODEL_MATRIX[3].y - land_at.y), 0.0);
	mine = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level && at.y < level) {
		discard;
	}
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 face = normalize(way);
	float along = max(dot(-look, face), 0.0);
	vec2 p = vec2(UV.x * 0.13, -UV.y) + mine * 7.0;
	vec3 col = stuff(which[0], p, far, 0.7) * tint[0] * (0.84 + 0.32 * mine.y);
	vec3 cork = stuff(which[1], p, far, 0.7) * tint[1];
	float bite = (textureLod(drifting, p * 0.9, 0.0).r - 0.5) * 1.2;
	col = mix(col, cork, smoothstep(0.40, 0.60, COLOR.g + bite * min(COLOR.g * 4.0, 1.0)));
	float rib = abs(fract(UV.x + 0.5) - 0.5);                    // 0 on the ridge of a rib
	float cushion = step(rib, 0.16) * step(fract(UV.y * 11.0 + floor(UV.x + 0.5) * 0.37), 0.42);
	vec3 needles = gold * (0.75 + 0.35 * mine.x);
	col = mix(col, needles * 0.62, mix(0.16 + 0.10 * COLOR.b, cushion * 0.75, smoothstep(16.0, 5.0, far)) * (0.5 + 0.5 * COLOR.b));
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at + vec3(way.x, 0.0, way.z) * 0.6, up + 0.4);
	float open = COLOR.r;
	vec3 light = from_sky(face) * mix(0.45, 1.0, open) + from_sun(face, free * mix(0.45, 1.0, open)) + from_fire(at, face);
	col *= light;
	float fuzz = pow(1.0 - along, 2.2) * mix(0.55, 1.0, COLOR.b);
	float behind = pow(max(dot(look, sun_to), 0.0), 3.0);
	col = mix(col, needles * (from_sky(vec3(0.0, 1.0, 0.0)) * 0.55 + sun_light * free * (0.35 + 1.5 * behind)), fuzz * (0.45 + 0.5 * behind * free));
	ALBEDO = through_air(col, at, eye);
}
