// Over the reeds: their tops as one sheet for whoever looks down on them. Gusts run over it as pale bands.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "res://lands/marsh/wind.gdshaderinc"
uniform float level = -1e6;
uniform float tile = 15.0;
uniform vec3 tint = vec3(1.0);
varying vec3 at;
varying vec3 way;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = NORMAL;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 face = normalize(way + vec3(0.0, 0.6, 0.0));
	float g = gust(at.xz);
	vec3 col = stuff(tile, at.xz + wind_way * g * 0.25, far, max(-look.y, 0.12)) * tint * (0.90 + 0.42 * g);
	float free = sun_free(at, 4.4);
	float through = pow(max(dot(look, sun_to), 0.0), 3.0);
	col *= from_sky(face) + sun_light * (clamp(dot(face, sun_to) * 0.6 + 0.35, 0.0, 1.0) + 0.6 * through) * free;
	ALBEDO = through_air(col, at, eye);
}
