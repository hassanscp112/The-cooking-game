// The inside of the bridge keeper's house: the light is the shops' (shops/room.gdshader), and what hangs from the beams sways a little, more when somebody walks below it.
// NORMAL says from where it hangs: x and z of the hook, in fours of metres, over y. Everything that stands fast has a NORMAL that looks down.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../../look/evening.gdshaderinc"
#include "../../shops/rest.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp_light = vec3(15.5, 11.0, 6.6);
uniform vec3 ember_light = vec3(4.2, 1.75, 0.62);
uniform float lamps = 1.0;
uniform float embers = 1.0;
uniform float open = 1.0;
uniform float ragged = 1.6;
uniform vec3 hooks = vec3(2.69, 4.0, 0.62);      // how high the hooks below are; from where on it is the upper floor; and so much below their hook things hang up there
uniform vec4 who[4];                             // people in here: x and z in the house, how high their feet are, how much they stir the air
varying vec3 at;
varying flat vec3 wears;
varying vec3 light;

void vertex() {
	vec3 v = VERTEX;
	if (NORMAL.y > 0.0) {
		vec2 hook = NORMAL.xz / NORMAL.y * 4.0;
		float t = TIME * 1.9 + hook.x * 5.1 + hook.y * 3.3;
		vec2 tilt = vec2(sin(t), cos(t * 0.83)) * 0.012;
		for (int i = 0; i < 4; i++) {
			vec2 way = hook - who[i].xy;
			float near = smoothstep(1.1, 0.15, length(way)) * who[i].w * step(abs(v.y - who[i].z - 2.2), 1.2);
			tilt += (way / max(length(way), 0.08) * 0.10 + vec2(sin(t * 2.6), cos(t * 2.2)) * 0.10) * near;
		}
		float down = v.y < hooks.y ? max(hooks.x - v.y, 0.0) : hooks.z;
		v.xz += tilt * down;
	}
	VERTEX = v;
	at = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	float w = floor(UV2.x + 0.5);
	wears = vec3(mod(w, 64.0), mod(floor(w / 64.0), 64.0), floor(w / 4096.0));
	vec2 l = COLOR.rg * COLOR.rg * 4.0;
	vec3 day = day_in(sky_up, sky_down, sun_light);
	light = lamp_light * (l.x * lamps) + day * (l.y * open) + ember_light * (UV2.y * UV2.y * 4.0 * embers) + vec3(0.15, 0.135, 0.12);
	light *= rest(light);
}

void fragment() {
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec3 a = texture(tiles, vec3(UV, wears.x)).rgb;
	vec3 b = texture(tiles, vec3(UV, wears.y)).rgb;
	vec3 c = texture(tiles, vec3(UV, wears.z)).rgb;
	float bite = sqrt(dot(a, GREY)) - 0.38;
	vec3 col = mix(a, b, step(0.5, COLOR.b - bite * ragged * step(0.01, COLOR.b)));
	col = mix(col, c, step(0.5, COLOR.a - bite * ragged * step(0.01, COLOR.a)));
	ALBEDO = keep(col * light);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
