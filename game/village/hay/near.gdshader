// The things in the hay barn, made like those of a room (tools/art/village/hay_near.py, pictures game/shops/tiles.png), but the barn has no walls: so sky, sun and moon light
// them like the village round them. COLOR: how much sky a corner sees, how much of the lantern, how much of the second tile and of the third.
// UV2.x: the three tiles, first + 64 * second + 4096 * third.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float lamp_power = 0.0;
uniform float ragged = 1.6;
varying vec3 at;
const float GLOW = 31.0;                                      // the tile of flames, NAMES in tools/shops/tiles.py
varying flat vec3 wears;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = floor(UV2.x + 0.5);
	wears = vec3(mod(w, 64.0), mod(floor(w / 64.0), 64.0), floor(w / 4096.0));
	VERTEX *= abs(wears.x - GLOW) < 0.5 && lamp_power < 0.02 ? 0.0 : 1.0;      // by day no flame
}

void fragment() {
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec3 a = texture(tiles, vec3(UV, wears.x)).rgb;
	vec3 b = texture(tiles, vec3(UV, wears.y)).rgb;
	vec3 c = texture(tiles, vec3(UV, wears.z)).rgb;
	float bite = sqrt(dot(a, GREY)) - 0.38;
	vec3 col = mix(a, b, step(0.5, COLOR.b - bite * ragged * step(0.01, COLOR.b)));
	col = mix(col, c, step(0.5, COLOR.a - bite * ragged * step(0.01, COLOR.a)));
	NORMAL = normalize(NORMAL);
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 left = past_people(at);
	EMISSION = col * (COLOR.r * left.x * from_sky(face) + mix(0.35, 1.0, COLOR.r) * left.y * from_sun(at, face) + vec3(1.0, 0.60, 0.28) * (2.6 * COLOR.g * lamp_power));
	EMISSION = mix(EMISSION, vec3(1.0, 0.72, 0.36) * 1.5 * lamp_power, step(abs(wears.x - GLOW), 0.5));
	ALBEDO = col * COLOR.r;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
