// All that grows on the cliff tops near the eye: one sheet of tufts that goes along with it, one card each. A tuft that leaves the sheet on one side comes in again on the other.
// A map says what grows where (grows.png: heather, how high the grass, sea pinks, wet ground). The way of doing it comes from the steppe's grass (lands/steppe/grass.gdshader).
// Drawn after the ink (it has ALPHA) and still knows what stands before what (depth_draw_always).
// Corner: VERTEX.xz its foot in the sheet (0 to 1), UV its corner, UV2 which way it stands and luck, COLOR more luck.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#include "res://lands/light.gdshaderinc"
#include "res://lands/cliffs/wind.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D ground : filter_nearest, repeat_disable;    // how high one stands, every half metre
uniform sampler2D grows_map : filter_linear, repeat_disable;
uniform sampler2D faces : filter_linear, repeat_disable;
uniform float box = 26.0;                                     // how wide the sheet is
uniform float inner = 0.0;                                    // and how wide the finer one that lies in it: nothing grows there twice
uniform float big = 1.0;                                      // far off one card stands for several plants
uniform vec3 hue[12];                                         // one for each picture
uniform float plain = 0.0;
varying vec3 at;
varying vec3 lit;
varying vec3 mine;

float high(vec2 p) {
	vec2 q = clamp(p / NEAR_WIDE + 0.5, 0.0, 1.0) * 1024.0;
	ivec2 i = ivec2(min(q, vec2(1022.99)));
	vec2 f = q - vec2(i);
	float a = texelFetch(ground, i, 0).r;
	float b = texelFetch(ground, i + ivec2(1, 0), 0).r;
	float c = texelFetch(ground, i + ivec2(0, 1), 0).r;
	float d = texelFetch(ground, i + ivec2(1, 1), 0).r;
	float low = min(min(a, b), min(c, d));
	return max(max(a, b), max(c, d)) - low > 1.3 ? low - 50.0 : mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec2 ahead = normalize(-INV_VIEW_MATRIX[2].xz + vec2(1e-4, 0.0));
	vec2 mid = eye.xz + ahead * box * 0.32;
	vec2 foot = VERTEX.xz * box;
	foot += box * floor((mid - foot) / box + 0.5);
	vec2 rel = abs(foot - mid) / box;
	float size = smoothstep(0.5, 0.38, max(rel.x, rel.y));
	if (inner > 0.0) {
		rel = abs(foot - eye.xz - ahead * inner * 0.32) / inner;
		size *= smoothstep(0.34, 0.47, max(rel.x, rel.y));
	}
	vec2 uv = in_near(foot);
	size *= step(max(abs(uv.x - 0.5), abs(uv.y - 0.5)), 0.496);
	vec4 m = textureLod(grows_map, uv, 0.0);
	vec3 f = textureLod(faces, uv, 0.0).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	float luck = UV2.y;
	float kin = textureLod(drifting, foot * 0.021 + 0.3, 0.0).r + (COLOR.g - 0.5) * 0.10;      // the same kinds stand together
	float which = 0.0;
	vec2 card = vec2(0.17, 0.13 + 0.30 * m.g);
	if (m.r > 0.30 + luck * 0.40) {                           // heather
		which = kin > 0.57 ? 4.0 : (kin < 0.43 ? 5.0 : 3.0);
		which = COLOR.b > 0.93 ? 2.0 : (COLOR.b < 0.07 ? 11.0 : (COLOR.b < 0.10 ? 8.0 : which));
		card = vec2(0.50, 0.46);
		card = which == 2.0 ? vec2(0.36, 0.62) : (which == 8.0 ? vec2(0.55, 0.62) : card);
	} else if (m.a > 0.35 + luck * 0.5 && COLOR.b > 0.45) {
		which = COLOR.b > 0.80 ? 10.0 : 7.0;
		card = which == 7.0 ? vec2(0.24, 0.42) : vec2(0.26, 0.66);
	} else if (m.b > 0.25 + luck * 0.75) {
		which = kin > 0.545 ? 9.0 : 6.0;
		card = which == 9.0 ? vec2(0.22, 0.17) : vec2(0.20, 0.21);
	} else {
		which = m.g > 0.40 ? (COLOR.b > 0.72 ? 2.0 : 1.0) : 0.0;
		card = m.g > 0.40 ? vec2(0.32, 0.06 + 0.62 * m.g) : card;
		size *= smoothstep(0.02, 0.10, m.g);
	}
	mine = hue[int(which)];
	size *= mix(0.75, 1.25, COLOR.g) * smoothstep(0.45, 0.65, face.y);
	vec2 to = normalize(foot - eye.xz + vec2(1e-3, 0.0));
	float a = (UV2.x - 0.5) * 1.8 * mix(0.3, 1.0, smoothstep(1.0, 7.0, distance(foot, eye.xz)));      // a tuft is one flat picture: it never turns its edge to the eye, and round our feet none lies across another
	vec2 across = vec2(-to.y, to.x) * cos(a) + to * sin(a);
	float y = high(foot);
	float far = distance(eye, vec3(foot.x, y, foot.y));
	float w = gust(foot, far);
	float up = UV.y;
	float tall = card.y * size * mix(1.0, big, 0.30);
	float shake = 0.06 * sin(TIME * (6.0 + 4.0 * luck) + foot.x * 2.1 + foot.y * 1.7) * (0.25 + w);
	float stiff = which > 2.5 && which < 5.5 || which == 11.0 ? 0.32 : 1.0;
	float lean = (0.14 + 0.75 * w + shake) * stiff * up * up * tall;
	at = vec3(foot.x, y - 0.03, foot.y);
	at.xz += across * (UV.x - 0.5) * 2.0 * card.x * big * min(size * 1.3, 1.0) + gale.xy * lean;
	at.xz += across * (COLOR.g - 0.5) * 0.5 * up * tall;
	at.xz += to * up * tall * 0.70 * smoothstep(9.0, 1.5, far);      // near our feet it leans away from the eye, or we would look down on an edge
	at.y += up * tall * (1.0 - 0.36 * w * up * stiff);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	if (size < 0.04) {
		VERTEX = vec3(0.0, -900.0, 0.0);
	}
	UV = (vec2(UV.x, 1.0 - UV.y) * 0.984 + 0.008 + vec2(mod(which, 4.0), floor(which / 4.0))) / vec2(4.0, 3.0);
	float free = sun_free(at, up * tall + 0.12);
	vec3 look = normalize(at - eye);
	float through = pow(max(dot(look, sun_to), 0.0), 3.0);
	float open = mix(mix(0.90, 0.62, clamp(tall * 2.0, 0.0, 1.0)), 1.06, up);
	mine *= (0.88 + 0.24 * COLOR.g) * mix(1.0, 1.0 + 0.22 * w, stiff * up);
	if (which == 9.0 || which == 6.0) {                      // their leaves are painted darker than the turf they lie in
		open *= mix(1.75, 1.0, up);
	}
	lit = (from_sky(face) * f.b + from_sun(face, free) + sun_light * free * through * up * vec3(0.42, 0.40, 0.28)) * open + from_fire(at, normalize(fire_at - at + vec3(0.0, 0.6, 0.0))) * open;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.40) {
		discard;
	}
	ALBEDO = through_air(mix(c.rgb, vec3(0.42), plain) * mine * lit, at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = 1.0;
}
