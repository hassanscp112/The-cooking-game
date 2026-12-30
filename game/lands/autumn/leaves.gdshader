// The leaves of autumn trees: pale pictures of real leaves, coloured by a row of tones from wine red over orange and gold to fir green.
// Which tone a tree has stands in its luck (x), and a bough goes a little up or down from there by its corner colour (b): the tops and rims turn first.
// Corner colour: how open it lies (r), how much it sways (g), its own tone (b).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint[8];                                         // the row of tones
uniform float spread = 0.42;                                 // how far the boughs of one tree differ
uniform float gain = 1.30;                                    // the pictures are pale
uniform float sway = 0.10;
uniform float trembles = 0.0;                                 // aspen: every leaf shakes by itself
uniform float lives = 1.0;                                    // how much light comes through a leaf
varying vec3 at;
varying vec3 way;
varying float up;
varying float tone;
varying flat float bright;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = max(at.y - foot.y, 0.0);
	float gust = 0.5 + 0.5 * sin(TIME * 0.7 - dot(foot.xz, vec2(0.050, 0.031)));      // the wind comes in waves over the land
	float t = TIME * 1.7 + foot.x * 0.9 + foot.z * 1.3;
	at.xz += (vec2(sin(t + at.y), 0.7 * cos(t * 0.8 + at.x)) * 0.5 + vec2(0.9, 0.45) * gust) * sway * COLOR.g;
	at.y += sin(t * 1.3 + at.x * 1.7) * 0.25 * sway * COLOR.g;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	tone = INSTANCE_CUSTOM.x + (COLOR.b - 0.5) * spread;
	bright = 0.86 + 0.28 * INSTANCE_CUSTOM.y;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec2 big = vec2(textureSize(sheet, 0));                     // a card seen from its edge would turn into smears: how small its dots are goes by its area
	vec2 gx = dFdx(UV) * big;
	vec2 gy = dFdy(UV) * big;
	vec4 c = textureLod(sheet, UV, max(0.5 * log2(max(abs(gx.x * gy.y - gx.y * gy.x), 1e-6)) + 0.25, 0.0));
	if (c.a < 0.42) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	float dye = (c.r - c.b) / max(c.r + c.b, 0.01);          // no two leaves of a bough have turned equally far
	float q = clamp(tone < 0.9 ? min(tone + dye * 0.75, 0.77) : tone, 0.0, 0.985) * 7.0;
	int i = int(q);
	vec3 own = mix(tint[i], tint[min(i + 1, 7)], fract(q));
	vec3 col = own * pow(c.g, 1.5) * gain * bright;
	float free = sun_free(at, up + 0.35);
	float open = COLOR.r;
	float side = clamp(dot(way, sun_to) * 0.55 + 0.45, 0.0, 1.0);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0) * lives;                    // the sun behind a leaf: it glows in its own colour
	vec3 glow = own * own * vec3(1.35, 1.45, 1.0) * c.g * bright;
	if (trembles > 0.0) {
		float wink = sin(TIME * (3.0 + 2.0 * rnd(floor(UV * 256.0))) + 40.0 * rnd(floor(UV * 256.0) + 9.0) + at.x * 3.0);
		side *= 1.0 + trembles * wink * 0.55;
	}
	vec3 lit = col * (from_sky(way) * open + sun_light * side * free * mix(0.22, 1.0, open) + from_fire(at, vec3(0.0, 1.0, 0.0)));
	lit += glow * sun_light * through * free * mix(0.30, 1.0, open);
	ALBEDO = through_air(lit, at, eye);
}
