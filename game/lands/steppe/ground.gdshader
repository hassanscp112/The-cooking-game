// The ground of the steppe: turf that the wind runs over in waves, and eight other stuffs by two maps.
// The rest works like lands/ground.gdshader: which way every half metre faces, and how much sky it sees, stands in a picture.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "res://lands/steppe/wind.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
uniform sampler2D lies : filter_linear, repeat_disable;       // bare earth, green turf, feather grass, gravel
uniform sampler2D more : filter_linear, repeat_disable, hint_default_transparent;      // black lava, red earth, larch woods, river pebbles
uniform sampler2D faces : filter_linear, repeat_disable;      // which way it faces (r: x, g: z), sky (b)
uniform float wide = 512.0;
uniform float which[10];                                      // turf, the four of `lies`, the four of `more`, and what is steep
uniform vec3 tint[10];
uniform vec2 steep = vec2(0.70, 0.58);
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the turf is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.6;
uniform vec3 bent_tint = vec3(1.0);                          // what a wave of wind makes of the turf
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (not_mine(at.xz)) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level && at.y < level) {
		discard;
	}
	vec2 uv = abs(wide - near_at.z) < 1.0 ? in_near(at.xz) : in_far(at.xz);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 f = texture(faces, uv).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	vec4 m = with_way(texture(lies, lying(at.xz, uv)), at.xz);
	vec4 n = texture(more, lying(at.xz, uv));
	float along = max(dot(-look, face), 0.05);
	vec3 a = stuff(which[0], at.xz, far, along);
	float bite = clamp((sqrt(dot(a * tint[0], GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4) * ragged;
	vec3 col = a * tint[0];
	float grass = 1.0;                                        // how much of it the wind can bend
	vec3 b = stuff(which[2], at.xz, far, along) * tint[2];
	col = mix(col, b, smoothstep(0.30, 0.70, m.g - bite * min(m.g * 6.0, 1.0)));
	float silver = smoothstep(0.34, 0.66, m.b - bite * min(m.b * 6.0, 1.0));
	col = mix(col, a * tint[3], silver);
	col *= hue(at.xz);
	float w = gust(at.xz, far);
	col *= mix(vec3(1.0), bent_tint * mix(1.0, 1.16, silver), w);
	if (n.b > 0.02) {
		b = stuff(which[7], at.xz, far, along) * tint[7];
		col = mix(col, b, smoothstep(0.44, 0.56, n.b - bite * min(n.b * 6.0, 1.0)));
	}
	if (m.a > 0.02) {
		b = stuff(which[4], at.xz, far, along) * tint[4];
		col = mix(col, b, smoothstep(0.42, 0.58, m.a - bite * min(m.a * 6.0, 1.0)));
	}
	if (m.r > 0.02) {
		b = stuff(which[1], at.xz, far, along) * tint[1];
		col = mix(col, b, smoothstep(0.42, 0.58, m.r - bite * min(m.r * 6.0, 1.0)));
	}
	if (n.g > 0.02) {
		b = stuff(which[6], at.xz, far, along) * tint[6];
		col = mix(col, b, smoothstep(0.42, 0.58, n.g - bite * min(n.g * 6.0, 1.0)));
	}
	if (n.r > 0.02) {
		b = stuff(which[5], at.xz, far, along) * tint[5];
		col = mix(col, b, smoothstep(0.42, 0.58, n.r - bite * min(n.r * 6.0, 1.0)));
	}
	if (n.a > 0.02) {
		b = stuff(which[8], at.xz, far, along) * tint[8];
		col = mix(col, b, smoothstep(0.42, 0.58, n.a - bite * min(n.a * 6.0, 1.0)));
	}
	float stone = smoothstep(steep.x, steep.y, face.y);
	if (stone > 0.02) {
		b = n.g > 0.3 ? stuff(which[6], side_of(at, face), far, 0.8) * tint[6] * 0.72 : stuff(which[9], side_of(at, face), far, 0.8) * tint[9];      // red land breaks off in red walls
		col = mix(col, b, smoothstep(0.46, 0.54, stone - bite * min(stone * 6.0, 1.0)));
	}
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at, 0.0);
	col *= from_sky(face) * f.b + from_sun(face, free) + from_fire(at, face);
	ALBEDO = through_air(col, at, eye);
}
