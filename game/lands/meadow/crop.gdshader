// The closed body of a standing crop: from above ears by the thousand, from the side its stalks. The single ears that stand over it are drawn by carpet.gdshader.
// Corner colour: which crop (r), how high up (g), 1: its side (b).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "fields.gdshaderinc"
#include "breeze.gdshaderinc"
uniform float stalks = 9.0;                                  // its tile
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying float side;
varying flat float which;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	up = COLOR.g;
	at.y -= 0.10 * gust(at.xz) * breeze.z * up;
	if (int(floor(COLOR.r * 255.0 + 0.5)) == 12) {           // the tall green by the water: close by its single blades stand there alone
		at.y -= (0.15 + 1.1 * up) * (1.0 - smoothstep(7.0, 17.0, distance(at.xz, (CAMERA_POSITION_WORLD.xz - land_at.xz))));
	}
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	way = NORMAL;
	side = COLOR.b;
	which = floor(COLOR.r * 255.0 + 0.5);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 face = normalize(way);
	float along = max(dot(-look, face), 0.05);
	vec2 field = vec2((which + 16.0 * 3.0) / 255.0, 0.1);
	int id = int(which);
	float g = gust(at.xz);
	vec3 col;
	float open = 1.0;
	if (side > 0.5) {
		vec2 q = vec2(abs(face.x) > abs(face.z) ? at.z : at.x, -at.y * 0.5);
		col = stuff(stalks, q, far, 0.8) * crop_tint[id] * 1.25;
		open = mix(0.45, 1.0, up);
	} else {
		col = crop_colour(field, at.xz + breeze.xy * g * 0.12, far, along) * mix(0.42, 1.0, smoothstep(2.0, 15.0, far));      // near by one looks down between the ears
		face = normalize(face - vec3(breeze.x, 0.0, breeze.y) * (g - 0.3) * 0.55 * breeze.z);      // bent ears turn their backs to the sky: a wave of light goes over the field
		col *= 1.0 + 0.40 * breeze.z * crop_rows[id].w * (g - 0.35);
	}
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at, mix(0.25, 0.85, up));
	float through = pow(max(dot(look, sun_to), 0.0), 3.0) * 0.40 * up * (1.0 - 0.7 * side);
	vec3 light = from_sky(face) * open + from_sun(face, free) * open + sun_light * vec3(1.05, 0.95, 0.6) * through * free + from_fire(at, face);
	ALBEDO = through_air(col * light, at, eye);
}
