// The hoods, sheets and wool on the lines inside the washer's house: lit like the room they hang in (shops/room.gdshader), and they swing.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../../look/evening.gdshaderinc"
#include "../../shops/rest.gdshaderinc"
#include "sway.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp_light = vec3(15.5, 11.0, 6.6);
uniform vec3 ember_light = vec3(4.2, 1.75, 0.62);
uniform float lamps = 1.0;
uniform float embers = 1.0;
uniform float open = 1.0;
varying vec3 at;
varying flat vec2 wears;
varying vec3 light;

void vertex() {
	at = swing((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, NORMAL, mat3(MODEL_MATRIX));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	float w = floor(UV2.x + 0.5);
	wears = vec2(mod(w, 64.0), mod(floor(w / 64.0), 64.0));
	vec2 l = COLOR.rg * COLOR.rg * 4.0;
	light = lamp_light * (l.x * lamps) + day_in(sky_up, sky_down, sun_light) * (l.y * open) + ember_light * (UV2.y * UV2.y * 4.0 * embers) + vec3(0.15, 0.135, 0.12);
	light *= rest(light);
}

void fragment() {
	vec3 a = texture(tiles, vec3(UV, wears.x)).rgb;
	vec3 b = texture(tiles, vec3(UV, wears.y)).rgb;
	float bite = sqrt(dot(a, vec3(0.3, 0.59, 0.11))) - 0.38;
	ALBEDO = keep(mix(a, b, step(0.5, COLOR.b - bite * 1.2 * step(0.01, COLOR.b))) * light);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
