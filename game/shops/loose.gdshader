// Loose stalks of hay and straw in a room, thinner than two dots. Lit like the room (room.gdshader), but they leave no depth: the ink would draw a black line
// on both sides of each, and a heap of hay would be a heap of black wire. Drawn from both sides, so one flat strip is a stalk.
// COLOR.rg: lamps and day. UV2: its tile and the embers, as in the room.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "../look/evening.gdshaderinc"
#include "rest.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp_light = vec3(15.5, 11.0, 6.6);
uniform vec3 ember_light = vec3(4.2, 1.75, 0.62);
uniform float lamps = 1.0;
uniform float embers = 1.0;
uniform float open = 1.0;
uniform float plain = 0.0;
varying vec3 at;
varying vec3 light;
varying flat float wears;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wears = mod(floor(UV2.x + 0.5), 64.0);
	vec2 l = COLOR.rg * COLOR.rg * 4.0;
	light = lamp_light * (l.x * lamps) + day_in(sky_up, sky_down, sun_light) * (l.y * open) + ember_light * (UV2.y * UV2.y * 4.0 * embers) + vec3(0.15, 0.135, 0.12);
	light *= rest(light);
}

void fragment() {
	vec3 col = textureLod(tiles, vec3(UV, wears), 1.0).rgb * COLOR.b * 2.0;      // no two stalks have the same colour
	col = mix(col, vec3(0.45), plain);
	ALBEDO = keep(col * light);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
	ALPHA = 1.0;
}
