// The short grass by the river: a sheet of tufts that goes along with the eye. A tuft that leaves it on one side comes in again on the other, on the ground that lies there, and the
// map of the ground says how much grows on it. Drawn after the ink (it has ALPHA) and yet it knows what stands before what (depth_draw_always): grass gets no black lines round each blade.
// The idea is the steppe's (lands/steppe/grass.gdshader). Corner: VERTEX.xz its foot in the sheet (0 to 1), UV its corner, UV2 which way it stands and luck, COLOR more luck.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#include "res://lands/light.gdshaderinc"
#include "res://lands/towers/lamps.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D ground : filter_nearest, repeat_disable;    // how high the ground is, every half metre
uniform sampler2D lies : filter_linear, repeat_disable;
uniform sampler2D faces : filter_linear, repeat_disable;
uniform sampler2D river : filter_linear, repeat_disable;      // how deep the water is (r)
uniform float box = 20.0;                                     // how wide the sheet is
uniform float inner = 0.0;                                    // and how wide the finer one that lies in it: nothing grows there twice
uniform vec2 card = vec2(0.20, 0.24);                         // half as wide, and how tall a tuft is
uniform vec3 tint = vec3(1.0);
uniform vec3 other = vec3(1.0);                              // where the meadow is dry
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
	vec2 mid = eye.xz + ahead * box * 0.34;
	vec2 foot = VERTEX.xz * box;
	foot += box * floor((mid - foot) / box + 0.5);
	vec2 rel = abs(foot - mid) / box;
	float size = smoothstep(0.5, 0.38, max(rel.x, rel.y));
	if (inner > 0.0) {
		rel = abs(foot - eye.xz - ahead * inner * 0.34) / inner;
		size *= smoothstep(0.34, 0.47, max(rel.x, rel.y));
	}
	vec2 uv = in_near(foot);
	size *= step(max(abs(uv.x - 0.5), abs(uv.y - 0.5)), 0.496);
	vec4 m = textureLod(lies, uv, 0.0);                       // litter, way, meadow, pebbles
	vec3 f = textureLod(faces, uv, 0.0).rgb;
	float luck = UV2.y;
	float none = max(max(m.r * 0.72, m.g * 1.35), m.a * 1.5) + textureLod(river, uv, 0.0).r * 20.0 + smoothstep(0.30, 0.12, f.b);
	float patch_ = textureLod(drifting, foot * 0.031, 0.0).r;      // grass grows in patches, never as even as a lawn
	size *= smoothstep(0.0, 0.30, 1.0 - none - COLOR.r * 0.45) * mix(0.55, 1.20, COLOR.g) * mix(0.55, 1.35, smoothstep(0.30, 0.70, patch_));
	vec2 cell = COLOR.b < 0.60 ? vec2(2.0, 1.0) : (COLOR.b < 0.93 ? vec2(0.0, 1.0) : vec2(1.0, 1.0));
	mine = mix(tint, other, clamp(m.b * 1.1 - 0.1 + (luck - 0.5) * 0.5, 0.0, 1.0)) * (0.84 + 0.32 * COLOR.r);
	vec2 to = normalize(foot - eye.xz + vec2(1e-3, 0.0));
	float a = (UV2.x - 0.5) * 2.0;                            // a tuft is one flat picture: it never turns its edge to the eye
	vec2 across = vec2(-to.y, to.x) * cos(a) + to * sin(a);
	float far = distance(eye.xz, foot);
	float up = UV.y;
	float tall = card.y * size * (cell.x == 1.0 ? 1.6 : 1.0);
	float gust = 0.5 + 0.5 * sin(TIME * 0.7 - dot(foot, vec2(0.050, 0.031)));
	float lean = (0.10 + 0.22 * gust + 0.05 * sin(TIME * (3.0 + 2.0 * luck) + foot.x * 2.1 + foot.y * 1.7)) * up * up * tall;
	at = vec3(foot.x, high(foot) - 0.03, foot.y);
	at.xz += across * (UV.x - 0.5) * 2.0 * card.x * min(size * 1.3, 1.1) + vec2(0.9, 0.45) * lean;
	at.xz += across * (COLOR.g - 0.5) * 0.6 * up * tall;
	at.xz += to * up * tall * 0.62 * smoothstep(9.0, 1.5, far);      // near our feet it leans away from the eye, or we would look down on an edge
	at.y += up * tall;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	if (size < 0.10) {
		VERTEX = vec3(0.0, -900.0, 0.0);
	}
	UV = (vec2(UV.x, 1.0 - UV.y) * 0.984 + 0.008 + cell) / 4.0;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	float free = sun_free(at, up * tall);
	float through = pow(max(dot(normalize(at - eye), sun_to), 0.0), 3.0);
	float open = mix(0.70, 1.06, up);
	lit = (from_sky(face) * f.b + from_sun(face, free) + sun_light * free * through * up * vec3(0.75, 0.68, 0.36)) * open + (from_fire(at, normalize(fire_at - at + vec3(0.0, 0.6, 0.0))) + from_lamps(at, face)) * open;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.40) {
		discard;
	}
	ALBEDO = through_air(mix(c.rgb, vec3(0.42), plain) * mine * lit, at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = 1.0;
}
