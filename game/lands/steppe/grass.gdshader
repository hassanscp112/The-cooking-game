// The steppe's grass: one sheet of tufts that goes along with the eye. A tuft that leaves it on one side comes in again on the other, on the ground that lies there,
// and the maps say what grows on it: turf, feather grass, green by the water, or nothing. The wind presses it down in the same waves that the ground shows.
// It is drawn after the ink (it has ALPHA) and still knows what stands before what (depth_draw_always): grass gets no black lines round each blade.
// Corner: VERTEX.xz its foot in the sheet (0 to 1), UV its corner, UV2 which way it stands and luck, COLOR more luck.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#include "res://lands/light.gdshaderinc"
#include "res://lands/steppe/wind.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D ground : filter_nearest, repeat_disable;    // how high the ground is, every half metre
uniform sampler2D lies : filter_linear, repeat_disable;
uniform sampler2D more : filter_linear, repeat_disable;
uniform sampler2D faces : filter_linear, repeat_disable;
uniform float box = 26.0;                                     // how wide the sheet is
uniform float inner = 0.0;                                    // and how wide the finer one that lies in it: nothing grows there twice
uniform vec2 card = vec2(0.55, 0.30);                         // half as wide, and how tall a tuft is
uniform vec3 turf = vec3(1.0);
uniform vec3 green = vec3(1.0);
uniform vec3 silver = vec3(1.0);
uniform vec3 bent_tint = vec3(1.0);
uniform float plain = 0.0;
varying vec3 at;
varying vec3 lit;
varying vec3 mine;

float high(vec2 p) {
	vec2 q = clamp((p - near_at.xy) / near_at.z + 0.5, 0.0, 1.0) * 1024.0;
	ivec2 i = ivec2(min(q, vec2(1022.99)));
	vec2 f = q - vec2(i);
	float a = texelFetch(ground, i, 0).r;
	float b = texelFetch(ground, i + ivec2(1, 0), 0).r;
	float c = texelFetch(ground, i + ivec2(0, 1), 0).r;
	float d = texelFetch(ground, i + ivec2(1, 1), 0).r;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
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
	vec4 m = textureLod(lies, uv, 0.0);
	vec4 n = textureLod(more, uv, 0.0);
	vec3 f = textureLod(faces, uv, 0.0).rgb;
	float luck = UV2.y;
	float none = max(max(m.r * 1.5, m.a * 0.95), max(n.r, n.a) * 1.8);
	size *= smoothstep(0.0, 0.25, 1.0 - none - COLOR.r * 0.35) * mix(0.72, 1.28, COLOR.g);
	float which = floor(COLOR.b * 2.99);                      // turf, turf, turf with ears
	mine = turf;
	vec2 big = vec2(1.0);
	if (m.b - 0.38 > luck * 0.62) {                           // feather grass
		which = 3.0 + step(0.5, COLOR.b);
		mine = silver;
		big = vec2(0.95, 2.0);
	} else if (n.a < 0.1 && m.g > 0.80 && COLOR.b > 0.55) {
		which = 7.0;
		mine = green;
		big = vec2(0.95, 1.7);
	} else if (m.g > 0.30 + luck * 0.40) {
		which = 5.0;
		mine = green;
		big = vec2(1.45, 1.1);
	} else if (COLOR.b > 0.955) {
		which = 6.0;
		mine = turf;
		big = vec2(0.85, 1.15);
	}
	vec2 to = normalize(foot - eye.xz + vec2(1e-3, 0.0));
	// a tuft is one flat picture: it never turns its edge to the eye. Neighbours stand nearly the same way, or two that go through each other are a cross from above
	float a = 0.85 * sin(foot.x * 0.83 + 1.9 * sin(foot.y * 0.61)) * sin(foot.y * 0.97 + 1.3 * sin(foot.x * 0.47) + 0.8) + (UV2.x - 0.5) * 0.36;
	vec2 across = vec2(-to.y, to.x) * cos(a) + to * sin(a);
	float far = distance(eye, vec3(foot.x, eye.y, foot.y));
	float w = gust(foot, far);
	float up = UV.y;
	float tall = card.y * size * big.y;
	float shake = 0.05 * sin(TIME * (5.0 + 3.0 * luck) + foot.x * 2.1 + foot.y * 1.7) * (0.35 + w);
	float lean = (0.16 + 0.62 * w + shake) * up * up * tall;
	at = vec3(foot.x, high(foot) - 0.03, foot.y);
	at.xz += across * (UV.x - 0.5) * 2.0 * card.x * big.x * min(size * 1.3, 1.0) + WIND_GO * lean;
	at.xz += across * (COLOR.g - 0.5) * 0.7 * up * tall;
	at.xz += to * up * tall * 0.62 * smoothstep(9.0, 1.5, far);      // near our feet it leans away from the eye, or we would look down on an edge
	at.y += up * tall * (1.0 - 0.34 * w * up);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	if (size < 0.04) {
		VERTEX = vec3(0.0, -900.0, 0.0);
	}
	UV = (vec2(UV.x, 1.0 - UV.y) * 0.984 + 0.008 + vec2(mod(which, 4.0), floor(which / 4.0))) / vec2(4.0, 2.0);
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	float free = sun_free(at, up * tall);
	vec3 look = normalize(at - eye);
	float through = pow(max(dot(look, sun_to), 0.0), 3.0);
	float open = mix(0.74, 1.06, up);
	mine *= hue(foot) * mix(vec3(1.0), bent_tint * (which > 2.5 && which < 4.5 ? 1.10 : 1.0), w) * (0.90 + 0.20 * COLOR.g);
	lit = (from_sky(face) * f.b + from_sun(face, free) + sun_light * free * through * up * vec3(0.75, 0.64, 0.42)) * open + from_fire(at, normalize(fire_at - at + vec3(0.0, 0.6, 0.0))) * open;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.40) {
		discard;
	}
	ALBEDO = through_air(mix(c.rgb, vec3(0.42), plain) * mine * lit, at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = 1.0;
}
