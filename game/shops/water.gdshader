// The brook that runs along the butcher's counter. Its light comes with it, like the room's (room.gdshader). UV: along and across, tiles of 2 m.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../look/evening.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec3 lamp_light = vec3(12.0, 8.0, 4.5);
uniform float lamps = 1.0;
uniform float open = 1.0;
uniform float plain = 0.0;
uniform vec3 lanterns[3];                  // where they hang, in the room: they break into dots on the waves
varying vec3 at;
varying vec3 here;
varying vec3 light;

void vertex() {
	here = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 l = COLOR.rg * COLOR.rg * 4.0;
	light = lamp_light * (l.x * lamps) + (sky_up * 3.0 + sky_down * 0.7 + sun_light * 0.7) * (l.y * open) + vec3(0.13, 0.135, 0.15);
	light *= 1.0 / (1.0 + 0.16 * max(light.r, max(light.g, light.b)));
}

void fragment() {
	vec2 f = floor(here.xz * 90.0) / 90.0;                           // dots as big as everything else here
	float n1 = texture(grit, vec2(f.x * 0.55 - TIME * 0.20, f.y * 2.6)).g;
	float n2 = texture(grit, vec2(f.x * 0.23 - TIME * 0.09 + 0.4, f.y * 1.3 + 0.2)).g;
	vec2 wave = (vec2(n1, n2) - 0.22) * vec2(0.5, 0.35);
	vec3 up = normalize(vec3(wave.x, 1.0, wave.y));
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	vec3 back = reflect(look, up);
	float edge = smoothstep(0.035, 0.0, min(min(here.z + 0.451, -0.204 - here.z), 1.0)) * step(-0.46, here.z);
	vec3 bed = vec3(0.050, 0.092, 0.084) * (0.6 + n2 * 1.8);
	float grazing = pow(1.0 - clamp(-look.y, 0.0, 1.0), 3.0);
	vec3 col = bed * light + vec3(0.055, 0.075, 0.075) * light * (0.3 + 2.2 * grazing) + vec3(0.02, 0.035, 0.036);
	col += light * 0.17 * step(0.335, n1 + 0.10 * edge) + light * 0.12 * step(0.30, n2) * edge;      // threads that run with it, white along the stone
	for (int i = 0; i < 3; i++) {
		vec3 to = normalize((MODEL_MATRIX * vec4(lanterns[i], 1.0)).xyz - at);
		col += vec3(1.0, 0.60, 0.24) * lamps * 0.75 * step(0.955, dot(to, back) + (n1 - 0.22) * 0.12);
	}
	if (plain > 0.5) {
		col = vec3(0.16, 0.20, 0.22) * (dot(light, vec3(0.33)) + 0.3) * (0.8 + n1);
	}
	ALBEDO = col;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
