// The brook that runs along the butcher's counter. Its light comes with it, like the room's (room.gdshader). UV: along and across, tiles of 2 m.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../look/evening.gdshaderinc"
#include "rest.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec3 lamp_light = vec3(15.5, 11.0, 6.6);
uniform float lamps = 1.0;
uniform float open = 1.0;
uniform float plain = 0.0;
uniform vec3 lanterns[3];                  // where they hang, in the room: they break into glints on the waves
varying vec3 at;
varying vec3 here;
varying vec3 light;

void vertex() {
	here = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 l = COLOR.rg * COLOR.rg * 4.0;
	light = lamp_light * (l.x * lamps) + day_in(sky_up, sky_down, sun_light) * (l.y * open) + vec3(0.15, 0.135, 0.12);
	light *= rest(light);
}

void fragment() {
	vec2 f = floor(here.xz * 90.0) / 90.0;                           // dots as big as everything else here
	float n1 = texture(grit, vec2(f.x * 0.22 - TIME * 0.090, f.y * 1.9)).g;                                     // long threads that run with it, two of
	float n2 = texture(grit, vec2(f.x * 0.34 - TIME * 0.165 + 0.4 + n1 * 0.12, f.y * 2.6 + 0.2)).g;          // them, each at its own pace
	float crest = texture(grit, vec2(f.x * 0.20 - TIME * 0.115, f.y * 3.1 + 0.6)).g;                            // the small crests a lamp glints on
	vec2 wave = (vec2(n1, n2) - 0.22) * vec2(0.5, 0.35);
	vec3 up = normalize(vec3(wave.x, 1.0, wave.y));
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	vec3 back = reflect(look, up);
	float edge = smoothstep(0.035, 0.0, min(min(here.z + 0.451, -0.204 - here.z), 1.0)) * step(-0.46, here.z);
	float grazing = pow(1.0 - clamp(-look.y, 0.0, 1.0), 3.0);
	vec3 bed = mix(vec3(0.085, 0.185, 0.175), vec3(0.24, 0.40, 0.36), smoothstep(0.15, 0.33, n2));
	vec3 col = (bed + vec3(0.16, 0.19, 0.18) * grazing) * light;
	col += light * vec3(0.30, 0.36, 0.34) * step(0.445, n1 + n2 - 0.14 + 0.12 * edge);                         // where both are high it foams a little
	for (int i = 0; i < 3; i++) {
		vec3 to = normalize((MODEL_MATRIX * vec4(lanterns[i], 1.0)).xyz - at);
		float near = smoothstep(0.86, 0.985, dot(to, back));
		col += vec3(1.0, 0.70, 0.38) * lamps * mix(0.30, 0.85, near) * step(mix(0.44, 0.268, near), crest);      // never a whole patch: that looks like spilled sand
	}
	if (plain > 0.5) {
		col = vec3(0.16, 0.20, 0.22) * (dot(light, vec3(0.33)) + 0.3) * (0.8 + n1);
	}
	ALBEDO = keep(col);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
