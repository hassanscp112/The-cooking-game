// The insides of the village's shops. What the lamps, the day in door and hatch, and the embers give to every place is worked out beforehand, with all
// the shade in it (tools/shops/light.py): here it is only said how strong each of them is at this hour. One thing to draw for a whole room.
// COLOR: lamps, day, how much of the second tile, how much of the third. UV2: the three tiles, first + 64 * second + 4096 * third, and embers.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../look/evening.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp_light = vec3(12.0, 8.0, 4.5);
uniform vec3 ember_light = vec3(4.2, 1.45, 0.42);
uniform float lamps = 1.0;                 // how strongly the lamps burn, 0 to 1
uniform float embers = 1.0;
uniform float open = 1.0;                  // 0: door and hatch are shut, no day gets in
uniform float ragged = 1.6;
uniform float plain = 0.0;                 // 1: the grey version, before anything has a colour
varying vec3 at;
varying flat vec3 wears;
varying vec3 light;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = floor(UV2.x + 0.5);
	wears = vec3(mod(w, 64.0), mod(floor(w / 64.0), 64.0), floor(w / 4096.0));
	vec2 l = COLOR.rg * COLOR.rg * 4.0;
	vec3 day = sky_up * 3.0 + sky_down * 0.7 + sun_light * 0.70;
	light = lamp_light * (l.x * lamps) + day * (l.y * open) + ember_light * (UV2.y * UV2.y * 4.0 * embers) + vec3(0.13, 0.135, 0.15);
	light *= 1.0 / (1.0 + 0.16 * max(light.r, max(light.g, light.b)));      // beside a lamp it is bright, not white
}

void fragment() {
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec3 a = texture(tiles, vec3(UV, wears.x)).rgb;
	vec3 b = texture(tiles, vec3(UV, wears.y)).rgb;
	vec3 c = texture(tiles, vec3(UV, wears.z)).rgb;
	float bite = sqrt(dot(a, GREY)) - 0.38;
	vec3 col = mix(a, b, step(0.5, COLOR.b - bite * ragged * step(0.01, COLOR.b)));
	col = mix(col, c, step(0.5, COLOR.a - bite * ragged * step(0.01, COLOR.a)));
	vec3 fine = light;
	if (plain > 0.5) {
		col = vec3(0.30 + 0.25 * sqrt(dot(textureLod(tiles, vec3(UV, wears.x), 8.0).rgb, GREY)));
		fine = vec3(dot(light, GREY)) * vec3(1.04, 1.0, 0.94) + 0.10;
	}
	ALBEDO = col * fine;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
