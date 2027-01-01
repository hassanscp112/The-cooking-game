// What hangs in the butcher's shop: the room's own paint and light (shops/room.gdshader), only that every piece hangs on its hook and swings.
// COLOR.a says which hook, from 1 on. The shade it stands in does not move with it: nobody sees that.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../../look/evening.gdshaderinc"
#include "../../shops/rest.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp_light = vec3(15.5, 11.0, 6.6);
uniform vec3 ember_light = vec3(4.2, 1.75, 0.62);
const int MOST = 48;
uniform vec3 hooks[MOST];                  // where they hang
uniform vec3 leans[MOST];                  // how far each hangs out of the straight now: sideways, to the front, turned
uniform int tail = -1;                     // the last one lies on the floor and slips into the wall: here the first number is how far
varying vec3 at;
varying flat float wears;
varying vec3 light;

void vertex() {
	int k = clamp(int(COLOR.a * 255.0 + 0.5) - 1, 0, MOST - 1);
	vec3 h = hooks[k];
	vec3 l = leans[k];
	vec3 p = VERTEX - h;
	float c = cos(l.z), s = sin(l.z);
	p = vec3(c * p.x + s * p.z, p.y, c * p.z - s * p.x);
	if (k == tail) {
		p.x += l.x;
		l.xy = vec2(0.0);
	}
	c = cos(l.x); s = sin(l.x);
	p = vec3(c * p.x - s * p.y, c * p.y + s * p.x, p.z);
	c = cos(l.y); s = sin(l.y);
	p = vec3(p.x, c * p.y + s * p.z, c * p.z - s * p.y);
	VERTEX = p + h;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wears = mod(floor(UV2.x + 0.5), 64.0);
	vec2 g = COLOR.rg * COLOR.rg * 4.0;
	light = lamp_light * g.x + day_in(sky_up, sky_down, sun_light) * g.y + ember_light * (UV2.y * UV2.y * 4.0) + vec3(0.15, 0.135, 0.12);
	light *= rest(light);
}

void fragment() {
	ALBEDO = keep(texture(tiles, vec3(UV, wears)).rgb * light);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
