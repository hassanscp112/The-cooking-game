// Both homes of the two neighbours: as in shops/room.gdshader (same tiles, same baked light), but a tile may also be dyed. UV2.x = first tile + 64 * second +
// 4096 * third + 262144 * dye. Made by tools/homes/make_two.py.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://look/evening.gdshaderinc"
#include "res://shops/rest.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp_light = vec3(15.5, 11.0, 6.6);
uniform vec3 ember_light = vec3(4.2, 1.75, 0.62);
uniform float lamps = 1.0;
uniform float embers = 1.0;
uniform float open = 1.0;
uniform float ragged = 1.6;
const vec3 GREY = vec3(0.3, 0.59, 0.11);
// '', red, ochre, blue, sage, pumpkin, cream, mauve, leaf, char, brown, snow, sky, rose, lime, night, pane: DYES in tools/homes/two.py. How bright the threads are comes from the tile
const vec3 DYES[16] = {vec3(1.0), vec3(0.50, 0.13, 0.09), vec3(0.66, 0.40, 0.13), vec3(0.14, 0.24, 0.42), vec3(0.34, 0.42, 0.26), vec3(0.72, 0.29, 0.08), vec3(0.80, 0.70, 0.52),
	vec3(0.42, 0.25, 0.36), vec3(0.20, 0.33, 0.12), vec3(0.09, 0.09, 0.09), vec3(0.28, 0.19, 0.12), vec3(0.88, 0.85, 0.77), vec3(0.32, 0.45, 0.54), vec3(0.62, 0.34, 0.33), vec3(0.46, 0.55, 0.20), vec3(0.075, 0.10, 0.19)};
varying vec3 at;
varying flat vec4 wears;
varying vec3 light;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = floor(UV2.x + 0.5);
	float t = mod(w, 262144.0);
	wears = vec4(mod(t, 64.0), mod(floor(t / 64.0), 64.0), floor(t / 4096.0), floor(w / 262144.0));
	vec2 l = COLOR.rg * COLOR.rg * 4.0;
	vec3 day = day_in(sky_up, sky_down, sun_light);
	light = lamp_light * (l.x * lamps) + day * (l.y * open) + ember_light * (UV2.y * UV2.y * 4.0 * embers) + vec3(0.15, 0.135, 0.12);
	light *= rest(light);
}

void fragment() {
	vec3 a = texture(tiles, vec3(UV, wears.x)).rgb;
	int dye = int(wears.w + 0.5);
	if (dye == 16) {                                            // the horn in a window: outside it is day, or it is night
		vec3 out_there = day_in(sky_up, sky_down, sun_light);
		float g = clamp(dot(out_there, GREY) * 0.9, 0.0, 1.0);
		out_there *= g * g;
		ALBEDO = keep(out_there * vec3(0.62, 0.58, 0.48) + vec3(0.008, 0.018, 0.034)) * (0.86 + 0.14 * a);
		FOG = air_to(at, CAMERA_POSITION_WORLD);
	} else {
	if (dye > 0) {                                              // the grain of the stuff stays, its colour goes
		float mean = dot(textureLod(tiles, vec3(UV, wears.x), 9.0).rgb, GREY);
		float grain = clamp(dot(a, GREY) / max(mean, 0.02), 0.35, 1.7);
		a = DYES[dye] * (dye == 11 || dye == 6 ? mix(1.0, grain, 0.45) : grain);      // white and cream are clean
	}
	vec3 b = texture(tiles, vec3(UV, wears.y)).rgb;
	vec3 c = texture(tiles, vec3(UV, wears.z)).rgb;
	float bite = sqrt(dot(a, GREY)) - 0.38;
	vec3 col = mix(a, b, step(0.5, COLOR.b - bite * ragged * step(0.01, COLOR.b)));
	col = mix(col, c, step(0.5, COLOR.a - bite * ragged * step(0.01, COLOR.a)));
	ALBEDO = keep(col * light);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
	}
}
