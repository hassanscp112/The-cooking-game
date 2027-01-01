// The insides of the village's shops. What the lamps, the day in door and hatch, and the embers give to every place is worked out beforehand, with all
// the shade in it (tools/shops/light.py): here it is only said how strong each of them is at this hour. One thing to draw for a whole room.
// COLOR: lamps, day, how much of the second tile, how much of the third. UV2: the three tiles, first + 64 * second + 4096 * third, and embers.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../look/evening.gdshaderinc"
#include "rest.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp_light = vec3(15.5, 11.0, 6.6);
uniform vec3 ember_light = vec3(4.2, 1.75, 0.62);
uniform float lamps = 1.0;                 // how strongly the lamps burn, 0 to 1
uniform float embers = 1.0;
uniform float open = 1.0;                  // 0: door and hatch are shut, no day gets in
uniform bool outside = false;              // it stands before the house: the day is the sky over it, and the sun only when no roof or tree is in its way
uniform float ragged = 1.6;
uniform float gleam = 0.0;                  // how much beaten metal shines, only where a shop asks for it
uniform float blades = 0.0;                 // where steel hangs flat on a wall and one looks down on it: how much of the lit floor it shows (the butcher)
uniform float plain = 0.0;                 // 1: the grey version, before anything has a colour
// what hangs on strings (bunches, braids, baskets) and leaves on their way down are part of the same piece: UV2.x carries on top the number of the string
uniform vec4 strings[64];                  // where it is tied, and how long it is. 0 long: a leaf that falls from there
uniform vec2 swings[64];                   // how far its lower end is out of plumb now, in metres (shops.gd)
// what is for sale: UV2.y says (place + 1) * 64 + the how many-th piece it is there, and behind the point how much light it has left while all others lie on it. 63: what holds them (tools/shops/stock.py)
uniform vec2 shelves[64];                  // how many are left at this place, and how many it holds when it is full (shops.gd)
varying vec3 at;
varying flat vec3 wears;
varying vec3 light;
varying vec3 bend;                         // the true bend of metal; straight up: not known (tools/shops/gloss.py)
const float OUT_SKY = 1.15;                // and how much of both a thing out there shows: as much as the wall behind it (village/village.gdshader)
const float OUT_SUN = 0.50;
const float COPPER = 17.0;                 // their places in TILES in tools/shops/tiles.py
const float IRON = 18.0;
const float TIN = 2.0;

// What a beaten pot shows of the room round it: dark below, a warm band where the lanterns hang, broken up as they are. It wanders when one walks by
vec3 shine(vec3 n, vec3 v, float dent, float iron) {
	vec3 r = reflect(-v, normalize(n + vec3(dent, dent * 0.6, -dent)));
	float round_ = atan(r.x, r.z);
	float band = smoothstep(-0.10, 0.30, r.y) * smoothstep(0.95, 0.45, r.y);
	float lit = 0.30 + 0.70 * smoothstep(0.25, 0.95, 0.5 + 0.5 * sin(round_ * 5.0 + r.y * 2.0));
	float below = blades * iron * smoothstep(-1.0, -0.2, r.y) * (1.0 - band) * smoothstep(0.35, 1.0, 0.5 + 0.5 * sin(round_ * 4.0 + r.y * 7.0));
	return mix(vec3(1.0, 0.70, 0.38), vec3(0.62, 0.60, 0.56), iron) * (band * lit + below);
}

void vertex() {
	float w = floor(UV2.x + 0.5);
	int string = int(floor(w / 262144.0)) - 1;
	w = mod(w, 262144.0);
	if (string >= 0) {
		vec4 tied = strings[string];
		if (tied.w > 0.0) {
			float down = clamp((tied.y - VERTEX.y) / tied.w, 0.0, 1.3);
			vec2 s = swings[string];
			VERTEX.xz += s * down;
			VERTEX.y += dot(s, s) * 0.5 * down / tied.w;
		} else {                               // it rocks from side to side on its way, lies there for a while, and the next one comes
			float t = fract(TIME / (13.0 + float(string % 5) * 2.7) + float(string) * 0.37) * 2.2;
			vec3 l = VERTEX - (tied.xyz - vec3(0.0, 4.3, 0.0));
			float fell = min(t, 1.0);
			float flies = 1.0 - smoothstep(0.96, 1.0, t);
			float rock = sin(t * 19.0 + float(string)) * flies;
			float turn = float(string) + t * 5.0 * flies + 5.0 * (1.0 - flies);
			l = vec3(l.x * cos(turn) - l.z * sin(turn), l.y + l.x * rock * 0.8, l.x * sin(turn) + l.z * cos(turn));
			l *= smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(2.0, 2.15, t));
			VERTEX = tied.xyz + vec3(rock * 0.22 + fell * cos(float(string)) * 0.35, mix(-0.0, 0.02 - tied.y, fell), cos(t * 13.0) * 0.12 * flies + fell * sin(float(string)) * 0.35) + l;
		}
	}
	float ember = UV2.y * UV2.y * 4.0;
	float covered = 1.0;
	if (UV2.y > 63.5) {
		float whose = floor(UV2.y);
		float piece = mod(whose, 64.0);
		vec2 shelf = shelves[int(whose / 64.0) - 1];
		float over = piece > 62.5 ? shelf.y : shelf.y - 1.0 - piece;      // so many lie on it when the place is full
		covered = mix((UV2.y - whose) / 0.98, 1.0, clamp((shelf.y - shelf.x) / max(over, 1.0), 0.0, 1.0));
		ember = 0.0;
		if (piece < 62.5 && piece > shelf.x - 0.5) {
			VERTEX = vec3(0.0);                // somebody has it
		}
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bend = NORMAL.y > 0.9998 ? vec3(0.0) : normalize(mat3(MODEL_MATRIX) * NORMAL);
	wears = vec3(mod(w, 64.0), mod(floor(w / 64.0), 64.0), floor(w / 4096.0));
	vec2 l = COLOR.rg * COLOR.rg * 4.0;
	light = lamp_light * (l.x * lamps) + ember_light * (ember * embers) + vec3(0.15, 0.135, 0.12);
	if (outside) {
		light *= covered;
		light = light * rest(light) * (0.62 * min(lamps, 1.0)) + (mix(sky_down, sky_up, 0.62) * OUT_SKY + sun_light * (OUT_SUN * sun_sees(at))) * (mix(0.16, 1.0, l.y / (l.y + 0.12)) * covered);
		light *= 1.22 / (1.0 + 0.30 * max(light.r, max(light.g, light.b)));      // late sun on a pale sack stays a sack
	} else {
		light += day_in(sky_up, sky_down, sun_light) * (l.y * open);
		light *= covered;
		light *= rest(light);
	}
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
	bool known = dot(bend, bend) > 0.5;
	if (gleam > 0.0 && (wears.x == COPPER || wears.x == IRON || known)) {
		float iron = float(wears.x != COPPER);
		float tin = float(wears.x == TIN);         // tin inside of copper, ground edges: the pale stone, without its grain
		col = mix(col, vec3(0.27, 0.265, 0.255), 0.72 * tin);
		vec3 n = normalize(cross(dFdy(at), dFdx(at)));
		vec3 v = normalize(CAMERA_POSITION_WORLD - at);
		n *= sign(dot(n, v));
		if (known) {
			n = normalize(bend);
		}
		float edge = 1.0 - max(dot(n, v), 0.0);
		vec3 s = shine(n, v, (dot(a, GREY) - 0.25) * 0.9, iron);
		col = col * mix(0.74, 0.92, iron) + s * gleam * mix(0.55, 0.16 + 0.16 * tin, iron) * (0.55 + 0.45 * edge);
	}
	if (plain > 0.5) {
		col = vec3(0.30 + 0.25 * sqrt(dot(textureLod(tiles, vec3(UV, wears.x), 8.0).rgb, GREY)));
		fine = vec3(dot(light, GREY)) * vec3(1.04, 1.0, 0.94) + 0.10;
	}
	ALBEDO = keep(col * fine);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
