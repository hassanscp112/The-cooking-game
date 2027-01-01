// Everything that stands close together near the eye: grass, wheat, flowers. One mesh of a few thousand cards that always lies before the eye; its rows and columns wrap round as
// one walks, so each spot of the land always has the same plant and nothing is kept in memory for it. Taken over from the farm meadow (game/lands/meadow) and given this land's light.
// Corner: x across (-1 to 1), y up (0 to 1), z which of the plant's cards; UV2: its place in the mesh. It is drawn after the ink lines and takes none.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled, depth_draw_always;

#include "res://look/evening.gdshaderinc"
#include "fields.gdshaderinc"
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 cells = vec2(8.0, 4.0);
uniform sampler2D high : filter_linear, repeat_disable;                // the land's own numbers, the ones feet stand on, in metres
uniform float lamp_power = 0.0;
uniform float gap = 0.34;
uniform float many = 96.0;                                             // plants along each side of the mesh
uniform float ahead = 13.0;                                            // its middle lies so far before the eye
uniform float soft = 0.7;                                             // so much blurrier than it could be: sharper ones twinkle in the wind
uniform float broad = 1.0;                                             // far off one card stands for several plants
uniform float from = 0.0;                                              // a second, looser mesh begins where the first one ends
uniform vec4 stand[16];                                                // height, width, how much of the ground it covers, how many of them flower
uniform vec4 looks[16];                                                // its pictures: two plain ones, two with flowers
uniform vec3 hue[16];
varying vec3 at;
varying vec3 mine;
varying vec3 light;                                                    // sky and sun, worked out at the corners: these cards are small
varying float low;
varying float glows;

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

float _tap(mat4 into, vec2 cell, vec3 p) {
	vec3 q = (into * vec4(p, 1.0)).xyz;
	return step(textureLod(sun_map, (clamp(vec2(q.x, 1.0 - q.y), 0.003, 0.997) + cell) * 0.25, 0.0).r, q.z);
}

/// sun_sees() with one look into each picture instead of four
float sun_quick(vec3 p) {
	vec2 o = abs(p.xz - sun_middle.xy) / sun_middle.zw;
	if (max(o.x, o.y) < 0.92) {
		return mix(_tap(sun_a, sun_cells.xy, p), _tap(sun_b, sun_cells.zw, p), sun_mix);
	}
	vec2 up = p.xz + sun_to.xz / max(sun_to.y, 0.20) * max(6.5 - p.y, 0.0);
	return smoothstep(0.40, 0.60, textureLod(crowns, (up - crowns_at.xy) / crowns_at.zw, 0.0).r);
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 f = -INV_VIEW_MATRIX[2].xyz;
	vec2 fwd = f.xz / max(length(f.xz), 0.25);
	vec2 mid = eye.xz + fwd * ahead;
	vec2 cell = UV2 + many * floor((mid / gap - UV2) / many + 0.5);
	vec4 luck = vec4(h1(cell), h1(cell + 57.0), h1(cell + 113.0), h1(cell + 211.0));
	vec2 foot = (cell + 0.5 + (luck.xy - 0.5) * 0.9) * gap;
	vec2 g = (foot - near_at.xy) * near_at.z;
	vec2 wide = vec2(textureSize(near_map, 0));
	int v = min(min(g.x, g.y), min(wide.x - g.x, wide.y - g.y)) < 2.0 ? 0 : int(texelFetch(near_map, ivec2(g + 0.5), 0).r * 255.0 + 0.5);
	int id = v >> 4;
	vec4 s = stand[id];
	float y = textureLod(high, (g + 0.5) / wide, 0.0).r;
	vec2 off = abs(foot - mid) / (many * gap * 0.5);
	float d = length(vec2(distance(foot, eye.xz), max(eye.y - y - s.x, 0.0)));       // none stands in the eye, but whoever looks down from above sees them all
	float stays = smoothstep(1.0, 0.82, max(off.x, off.y)) * (from > 0.0 ? smoothstep(from, from + 4.0, d) : smoothstep(0.3, 1.5, d));
	float cover = s.z * float(v & 15) / 15.0;
	if (luck.y * 0.999 >= cover || stays < 0.02) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		at = VERTEX;
	} else {
		float n = textureLod(gusts, foot * 0.031 + 0.17, 0.0).r;                 // flowers of a kind keep together
		float n2 = textureLod(gusts, foot * 0.047 + 0.61, 0.0).r;
		vec4 l = looks[id];
		vec2 own = vec2(h1(cell + 113.0 + VERTEX.z * 37.0), h1(cell + 307.0 + VERTEX.z * 53.0));       // each card its own picture
		float bloom = step(own.x, s.w * mix(0.25, 1.9, smoothstep(0.40, 0.62, n)));
		float pic = bloom > 0.5 ? (n2 + (own.y - 0.5) * 0.10 > 0.5 ? l.z : l.w) : (own.y > 0.5 ? l.x : l.y);
		// for whoever looks down on them at most 26 degrees between two. Across the field each plant opens like a book, or there would be a parting wherever one looks along the rows
		float across = smoothstep(1.2, 3.0, distance(foot, eye.xz) / max(eye.y - y - s.x, 0.3));
		float a = combed(foot) + (luck.w - 0.5) * mix(0.24, from > 0.0 ? 3.14 : 0.9, across) + (VERTEX.z - 0.5) * mix(0.22, 1.5, across);
		vec2 along = vec2(cos(a), sin(a));
		float tall = s.x * (0.78 + 0.44 * fract(luck.x * 7.3 + luck.y)) * (0.80 + 0.36 * n) * stays;
		vec2 p = foot + along * VERTEX.x * s.y * 0.5 * broad + vec2(-along.y, along.x) * VERTEX.z * 0.12;
		float blows = gust(foot);
		float t = TIME * 2.1 + foot.x * 1.3 + foot.y * 0.9;
		float bend = VERTEX.y * VERTEX.y * tall * BREEZE.z;
		p += (BREEZE.xy * (0.10 + 0.46 * blows) + vec2(sin(t), cos(t * 0.83)) * (0.05 + 0.05 * blows)) * bend;
		float press = 0.0;
		vec2 shade = vec2(1.0);
		for (int i = 0; i < people_n; i++) {                                    // it makes way for whoever walks through it, and they throw their shade on it
			vec3 o = vec3(foot.x, y, foot.y) - people[i].xyz;
			float r = length(o.xz);
			if (r < 5.0 && abs(o.y) < 2.5) {
				float push = smoothstep(0.62, 0.10, r);
				press = max(press, push);
				p += o.xz / max(r, 0.05) * push * 0.42 * VERTEX.y * min(tall * 1.6, 1.0);
				shade.x *= 1.0 - 0.45 * smoothstep(0.75, 0.15, r);
				shade.y *= _past(vec3(p.x, y + VERTEX.y * tall, p.y), sun_to, 9.0, people[i]);
			}
		}
		at = vec3(p.x, y - 0.03 + VERTEX.y * tall * (1.0 - 0.45 * press) - 0.14 * blows * bend, p.y);
		mine = hue[id] * DIM * (0.86 + 0.28 * luck.x) * (1.0 + 0.26 * (blows - 0.35) * VERTEX.y);
		vec4 m = textureLod(near_soft, (g + 0.5) / wide, 0.0);
		vec3 look = normalize(at - eye);
		float through = pow(max(dot(look, sun_to), 0.0), 2.0);
		vec3 face = normalize(vec3(-look.x * 0.35, 1.0, -look.z * 0.35));
		float free = sun_quick(vec3(p.x, y + 0.10 + VERTEX.y * tall, p.y)) * shade.y;
		light = from_sky(vec3(0.0, 1.0, 0.0)) * (m.g * shade.x)
				+ sun_light * (free * mix(0.35, 1.0, m.g)) * (clamp(dot(face, sun_to) * 0.85 + 0.15, 0.0, 1.0) + vec3(1.10, 1.0, 0.62) * (through * 0.45));
		glows = textureLod(glow, (g + 0.5) / wide, 0.0).r;
		low = mix(mix(0.90, 0.50, clamp(tall * 1.8, 0.0, 1.0)), 1.0, smoothstep(0.0, 0.7, VERTEX.y));       // tall grass is dark down at its foot, a lawn is not
		UV.x = fract(own.y * 7.0) > 0.5 ? 1.0 - UV.x : UV.x;
		UV = (vec2(mod(pic, cells.x), floor(pic / cells.x)) + mix(vec2(0.5 / 128.0), vec2(127.5 / 128.0), vec2(UV.x, 1.0 - UV.y))) / cells;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	}
}

void fragment() {
	vec4 c = texture(sheet, UV, soft);
	if (c.a < 0.12) {
		discard;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 col = c.rgb * mine * low;
	EMISSION = col * (light + vec3(1.0, 0.60, 0.28) * (2.6 * glows * lamp_power));
	ALBEDO = col;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
	ALPHA = smoothstep(0.12, 0.62, c.a);                     // a blade thinner than a dot is a breath of green there, not a dot that comes and goes
}
