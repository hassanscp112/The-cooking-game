// Everything that stands close together near the eye: ears, grass, flowers. One mesh of a few thousand cards that always lies before the eye; its rows and columns wrap round
// as one walks, so each spot of the land always has the same plant and nothing is kept in memory for it. The maps say what grows there and how high the ground is.
// Corner: x across (-1 to 1), y up (0 to 1), z which of the plant's cards; UV2: its place in the mesh. It is drawn after the ink lines and takes none.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#include "../light.gdshaderinc"
#include "breeze.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(8.0, 4.0);
uniform sampler2D high : filter_linear, repeat_disable;
uniform sampler2D fields : filter_nearest, repeat_disable;
uniform sampler2D lies : filter_linear, repeat_disable;
uniform sampler2D faces : filter_linear, repeat_disable;
uniform float gap = 0.5;
uniform float many = 80.0;                                    // plants along each side of the mesh
uniform float ahead = 15.0;                                  // its middle lies so far before the eye
uniform float broad = 1.0;                                   // far off one card stands for several plants
uniform float from = 0.0;                                    // a second, looser mesh begins where the first one ends
uniform vec4 stand[16];                                      // height, width, how much of the ground it covers, how many of them flower
uniform vec4 looks[16];                                      // its pictures: two plain ones, two with flowers
uniform vec3 hue[16];
uniform float plain = 0.0;
varying vec3 at;
varying vec3 mine;
varying float up;
varying float tall;
varying float open;

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

/// which way the plants of a place stand: the same for neighbours, turning slowly over the field like grain that was drilled or combed by the wind. Never at random: cards that go
/// through each other steeply are a cross for whoever looks down on them
float combed(vec2 p) {
	return 1.2 * sin(p.x * 0.055 + 1.4 * sin(p.y * 0.019)) + 1.2 * sin(p.y * 0.063 + 1.1 * sin(p.x * 0.023) + 2.0);
}

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 f = -INV_VIEW_MATRIX[2].xyz;
	vec2 fwd = f.xz / max(length(f.xz), 0.25);
	vec2 mid = eye.xz + fwd * ahead;
	vec2 cell = UV2 + many * floor((mid / gap - UV2) / many + 0.5);
	vec4 luck = vec4(h1(cell), h1(cell + 57.0), h1(cell + 113.0), h1(cell + 211.0));
	vec2 foot = (cell + 0.5 + (luck.xy - 0.5) * 0.9) * gap;
	vec2 uv = foot / NEAR_WIDE + 0.5;
	int id = int(texelFetch(fields, clamp(ivec2(uv * vec2(textureSize(fields, 0))), ivec2(0), textureSize(fields, 0) - 1), 0).r * 255.0 + 0.5) & 15;
	vec4 s = stand[id];
	vec4 m = textureLod(lies, uv, 0.0);
	vec2 off = abs(foot - mid) / (many * gap * 0.5);
	float y = textureLod(high, (foot / NEAR_WIDE * 1024.0 + 512.5) / 1025.0, 0.0).r;
	float d = length(vec2(distance(foot, eye.xz), max(eye.y - y - s.x, 0.0)));       // none stands in the eye, but whoever looks down from above sees them all
	float stays = smoothstep(1.0, 0.82, max(off.x, off.y)) * (from > 0.0 ? smoothstep(from, from + 4.0, d) : smoothstep(0.3, 1.5, d));
	float cover = s.z * (1.0 - smoothstep(0.30, 0.55, m.r)) * (1.0 - smoothstep(0.35, 0.6, m.g)) * (1.0 - 0.8 * m.a);
	float n = textureLod(gusts, foot * 0.031 + 0.17, 0.0).r;                    // flowers of a kind keep together
	float n2 = textureLod(gusts, foot * 0.047 + 0.61, 0.0).r;
	vec4 l = looks[id];
	vec2 own = vec2(h1(cell + 113.0 + VERTEX.z * 37.0), h1(cell + 307.0 + VERTEX.z * 53.0));       // each card its own picture: twice the same one behind itself makes columns of flowers
	float bloom = step(own.x, s.w * mix(0.25, 1.9, smoothstep(0.40, 0.62, n)));
	float pic = bloom > 0.5 ? (n2 + (own.y - 0.5) * 0.10 > 0.5 ? l.z : l.w) : (own.y > 0.5 ? l.x : l.y);
	// for whoever looks down on them at most 26 degrees between two. Across the field that would leave a parting wherever one looks along the rows: there each plant opens like a book
	float across = smoothstep(1.2, 3.0, distance(foot, eye.xz) / max(eye.y - y - s.x, 0.3));
	float a = combed(foot) + (luck.w - 0.5) * mix(0.24, from > 0.0 ? 3.14 : 0.9, across) + (VERTEX.z - 0.5) * mix(0.22, 1.5, across);
	vec2 along = vec2(cos(a), sin(a));
	float grown = (0.78 + 0.44 * fract(luck.x * 7.3 + luck.y)) * (0.80 + 0.36 * n) * stays;
	tall = s.x * grown;
	if (luck.y * 0.999 > cover || stays < 0.02 || max(abs(foot.x), abs(foot.y)) > 254.0) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		at = VERTEX;
	} else {
		vec2 p = foot + along * VERTEX.x * s.y * 0.5 * broad + vec2(-along.y, along.x) * VERTEX.z * 0.12;
		float g = gust(foot);
		float t = TIME * 2.1 + foot.x * 1.3 + foot.y * 0.9;
		float bend = VERTEX.y * VERTEX.y * tall * breeze.z;
		p += (breeze.xy * (0.10 + 0.46 * g) + vec2(sin(t), cos(t * 0.83)) * (0.05 + 0.05 * g)) * bend;
		at = vec3(p.x, y - 0.03 + VERTEX.y * tall - 0.14 * g * bend, p.y);
		mine = hue[id] * (0.86 + 0.28 * luck.x) * (1.0 + 0.30 * breeze.z * (g - 0.35) * VERTEX.y);
		VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	}
	vec3 fc = textureLod(faces, uv, 0.0).rgb;
	open = fc.b;
	up = UV.y;
	UV.x = fract(own.y * 7.0) > 0.5 ? 1.0 - UV.x : UV.x;
	UV = (vec2(mod(pic, cells.x), floor(pic / cells.x)) + mix(vec2(0.5 / 128.0), vec2(127.5 / 128.0), vec2(UV.x, 1.0 - UV.y))) / cells;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.40) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	vec3 col = mix(c.rgb, vec3(0.42), plain) * mine;
	float free = sun_free(at, up * tall + 0.25);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0);
	vec3 face = normalize(vec3(-look.x * 0.35, 1.0, -look.z * 0.35));
	float low = mix(mix(0.92, 0.58, clamp(tall * 1.8, 0.0, 1.0)), 1.0, smoothstep(0.0, 0.6, up));       // tall grass is dark down at its foot, a pasture is not
	col *= (from_sky(vec3(0.0, 1.0, 0.0)) * open + from_sun(face, free) + sun_light * vec3(1.10, 1.0, 0.62) * through * free * 0.45) * low + from_fire(at, vec3(0.0, 1.0, 0.0));
	ALBEDO = through_air(col, at, eye);
	ALPHA = 1.0;
}
