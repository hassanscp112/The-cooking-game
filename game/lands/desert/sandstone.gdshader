// The desert's sandstone: walls, towers, the bridge. Every layer of the land has its own colour (beds), dark varnish runs down in streaks, the wall is fluted like
// run wax (reliefs), sand lies on what is flat, and the tops are pale. How much sky a corner sees and at which of eight hours the sun reaches it comes with the shape.
// Corner colour: sky (r), how pale (g), how much sand lies there (b), inside the gorge (a). UV.x: which layer, 0 to 1 is 320 m.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
uniform sampler2D beds : source_color, filter_linear, repeat_disable;
uniform sampler2D reliefs : filter_linear_mipmap, repeat_enable;
uniform float which[5];                                       // the rock, the dark skin on it, the pale tops, the sand, holes
uniform vec3 tint[5];
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the first stuff is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.4;
uniform float wax = 40.0;                                    // over how many metres the flutes come again
uniform float waxed = 0.8;                                   // how deep they look
uniform float skin = 0.5;                                    // how much of it is dark
uniform float banded = 1.0;                                  // how clearly the layers differ
uniform float flat_ = 0.12;
uniform vec4 seep = vec4(0.0);                                // where water comes out of the wall: z, height, how wide, how much
uniform float seep_green = 12.0;
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float free;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	free = dot(CUSTOM0, hours_a) + dot(CUSTOM1, hours_b);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 cut = mat3(INV_VIEW_MATRIX) * normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cut *= sign(dot(cut, way) + 1e-5);
	vec3 face = normalize(mix(normalize(way), cut, flat_));
	vec3 a = abs(way);
	bool east = a.x > a.z;
	vec2 wall = vec2(east ? at.z : at.x, -at.y);
	float upright = smoothstep(0.80, 0.45, face.y);
	vec4 w = texture(reliefs, wall / wax + (east ? 0.0 : 0.37));
	vec4 w2 = texture(reliefs, wall / (wax * 0.23) + (east ? 0.21 : 0.63));
	vec2 lean = ((w.rg - 0.5) * 2.0 + (w2.rg - 0.5) * 1.1 * smoothstep(120.0, 30.0, far)) * waxed * upright;
	face = normalize(face + (east ? vec3(0.0, lean.y, lean.x) : vec3(lean.x, lean.y, 0.0)));
	float open = COLOR.r * mix(1.0, w.b * 1.15, 0.8 * upright * min(waxed, 1.0));
	float along = max(dot(-look, face), 0.05);
	vec2 p = side_of(at, way);
	vec3 s = stuff(which[0], p, far, along) * tint[0];
	float bite = clamp((sqrt(dot(s, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	// the dark skin: long streaks, where water ran down and dried. A layer's colour fades before it meets one, so the two never cross
	float run = textureLod(drifting, vec2(wall.x * 0.031 + (east ? 0.0 : 0.5), wall.y * 0.0021), 0.0).r + 0.55 * textureLod(drifting, vec2(wall.x * 0.13, wall.y * 0.0052 + 0.3), 0.0).r;
	float edge = 1.02 - skin * 0.55;
	vec3 bed = mix(textureLod(beds, vec2(0.5, 1.0 - UV.x), 0.0).rgb * 2.0, vec3(0.97, 0.95, 0.94), smoothstep(edge - 0.16, edge + 0.04, run) * upright * (1.0 - COLOR.g));
	vec3 col = s * mix(vec3(1.0), bed, banded) * (0.80 + 0.40 * textureLod(drifting, vec2(wall.x * 0.007, wall.y * 0.011) + 0.13, 0.0).r);
	float dark = smoothstep(edge, edge + 0.40, run) * upright * (1.0 - COLOR.g) * smoothstep(0.15, 0.4, COLOR.r);
	if (dark > 0.02) {
		col = mix(col, stuff(which[1], p, far, along) * tint[1] * mix(vec3(1.0), bed, 0.5 * banded), smoothstep(0.42, 0.58, dark - bite * ragged * min(dark * 5.0, 1.0)) * 0.85);
	}
	if (COLOR.g > 0.02) {
		vec3 b = stuff(which[2], p, far, along) * tint[2] * mix(vec3(1.0), bed, 0.45 * banded);
		col = mix(col, b, smoothstep(0.42, 0.58, COLOR.g - bite * ragged * min(COLOR.g * 6.0, 1.0)));
	}
	if (COLOR.b > 0.02) {
		vec3 b = stuff(which[3], p, far, along) * tint[3];
		float on = smoothstep(0.44, 0.56, COLOR.b - bite * ragged * min(COLOR.b * 6.0, 1.0));
		col = mix(col, b, on);
		face = normalize(mix(face, normalize(way), on));
	}
	if (seep.w > 0.0 && far < 160.0 && east) {
		float d = abs(at.z - seep.x + (textureLod(drifting, vec2(at.z * 0.07, at.y * 0.012), 0.0).r - 0.5) * 7.0) / seep.z;
		float wet = smoothstep(1.0, 0.55, d) * smoothstep(seep.y, seep.y * 0.55, at.y + (w.a - 0.5) * 3.0) * seep.w;
		col = mix(col, stuff(seep_green, p, far, along) * 1.2, smoothstep(0.46, 0.54, wet * smoothstep(seep.y * 0.62, 0.0, at.y) * 1.1 - bite));
		col *= mix(1.0, 0.42, wet);
	}
	col = mix(col, vec3(0.42), plain);
	float sun = free;
	if (clouds.x > 0.0) {
		vec2 c = (at.xz - sun_to.xz / max(sun_to.y, 0.2) * at.y) * clouds.y + clouds.zw;
		sun *= 1.0 - clouds.x * smoothstep(0.42, 0.62, textureLod(drifting, c, 0.0).r);
	}
	// deep in the gorge the light comes down from wall to wall: redder, and stronger the higher one looks. In every other nook only a little comes back
	float deep = 1.0 - smoothstep(0.0, 0.42, open);
	float noon = smoothstep(0.05, 0.65, sun_to.y);
	vec3 glow = vec3(1.0, 0.66, 0.47) * (sky_up * 0.95 + sun_light * 0.85 * noon) * deep * COLOR.a * mix(0.75, 1.25, smoothstep(2.0, 70.0, at.y)) * (0.80 + 0.5 * dot(face, normalize(vec3(-sun_to.x, 0.9, -sun_to.z)))) * mix(0.75, 1.0, w.b);
	glow += vec3(1.0, 0.78, 0.66) * sky_down * deep * (1.0 - COLOR.a) * 0.78;
	col *= from_sky(face) * open + glow + from_sun(face, sun * mix(0.6, 1.0, min(open * 1.4, 1.0))) + from_fire(at, face);
	ALBEDO = through_air(col, at, eye);
}
