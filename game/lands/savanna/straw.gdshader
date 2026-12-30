// Long grass to the edge of the world. Nobody keeps a place for each tuft: a square patch of them is laid out where one looks (straw.gd), and this shader
// asks the pictures of the land how high the ground is there and how high the grass stands. Near ones are two cards that meet at one end (through
// each other they would be a cross for whoever looks down), further ones low wide
// pictures that turn to the eye. It is drawn after everything solid and hides itself by its own depth, so the ink never draws a line round a blade.
// Corner: VERTEX its foot in the patch, UV its place in the picture (x across, y up), UV2 luck.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D near_high : filter_linear, repeat_disable;
uniform sampler2D far_high : filter_linear, repeat_disable;
uniform sampler2D near_grows : filter_linear, repeat_disable;  // how high it stands (r), how red (g), how green (b)
uniform sampler2D far_grows : filter_linear, repeat_disable;
uniform float far_wide = 1024.0;
uniform vec2 from = vec2(0.0, 1.0);                          // between which distances it grows in, and
uniform vec2 until = vec2(24.0, 30.0);                       // between which it goes again
uniform vec2 size = vec2(1.0, 1.1);
uniform float even = 0.0;                                    // 1: far away, no dark foot and no bright top, or every row of it is a line
uniform float turns = 0.0;                                   // 1: it faces the eye
uniform vec2 cells = vec2(4.0, 1.0);
uniform float patch_ = 6.0;
uniform vec3 gold = vec3(1.0);
uniform vec3 red = vec3(0.88, 0.78, 0.69);
uniform vec3 green = vec3(0.68, 0.74, 0.56);
uniform float wind = 1.0;
uniform vec3 walker = vec3(0.0, -90.0, 0.0);                 // it gives way to whoever walks through it
uniform float level = -1e6;
varying vec3 body;
varying vec4 haze_;
varying vec3 shine;
varying float up;

vec2 luck2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 foot = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	vec2 cell = floor((MODEL_MATRIX[3].xz - land_at.xz) / patch_ + 0.5);
	vec2 l = luck2(cell * 7.31 + UV2 * 91.7);                  // no two patches have the same luck
	foot.xz += (l - 0.5) * patch_ * 0.10;
	vec2 at = foot.xz / NEAR_WIDE + 0.5;
	vec3 g;
	vec2 off = abs(at - 0.5);
	if (max(off.x, off.y) < 0.497) {
		foot.y = textureLod(near_high, at, 0.0).r;
		g = textureLod(near_grows, at, 0.0).rgb;
	} else {
		at = foot.xz / far_wide + 0.5;
		foot.y = textureLod(far_high, at, 0.0).r;
		g = textureLod(far_grows, at, 0.0).rgb;
	}
	float d = distance(foot, eye);
	float there = smoothstep(from.x, from.y, d + (l.y - 0.5) * (from.y - from.x)) * (1.0 - smoothstep(until.x, until.y, d + l.x * (until.y - until.x) * 0.5));
	float tall = g.r * (0.66 + 0.50 * l.x) * there;
	if (tall < 0.17 + 0.16 * l.y) {
		tall = 0.0;
	}
	vec3 to = eye - foot;
	vec2 across = normalize(vec2(to.z, -to.x));
	vec2 middle = across * 0.5;
	if (turns < 0.5) {
		float a = UV2.y * 6.2831853;
		across = UV.x > 1.5 ? vec2(cos(a + 1.05), sin(a + 1.05)) : vec2(cos(a), sin(a));
		middle = vec2(cos(a + 0.525), sin(a + 0.525)) * 0.433;
	} else {                                                 // each a little its own way, or from a hill they stand in rows round the eye
		float a = (l.x - 0.5) * 1.5 * (1.0 - even * 0.5);
		across = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * across;
		middle = across * 0.5;
	}
	float side = UV.x > 1.5 ? UV.x - 2.0 : UV.x;
	up = UV.y;
	float h = size.y * tall * up;
	vec2 out_ = across * side - middle;
	vec3 p = foot + vec3(out_.x, 0.0, out_.y) * size.x * (tall > 0.0 ? 0.55 + 0.45 * smoothstep(0.1, 0.7, tall) : 0.0);
	p.y += h - 0.13;
	// the wind comes in long waves over the plain; where one passes the grass bows and shows its pale side
	vec2 w = foot.xz * 0.0135 - vec2(0.80, 0.34) * TIME * 0.055;
	float wave = smoothstep(0.40, 0.68, textureLod(drifting, w, 0.0).r) * wind;
	float shake = sin(TIME * (2.2 + l.x) + foot.x * 1.3 + foot.z * 0.9);
	float bow = min((0.10 + 0.34 * wave) * wind, 0.62) + 0.035 * shake * (0.4 + wave);
	p.xz += vec2(0.92, 0.39) * bow * up * up * tall * size.y;
	p.y -= bow * bow * up * tall * size.y * 0.7;
	vec2 push = foot.xz - walker.xz;                           // nothing grows into the eye
	float near = length(push);
	float aside = smoothstep(1.25, 0.25, near) * step(abs(walker.y - 1.6 - foot.y), 2.2);
	p.xz += push / max(near, 0.05) * aside * 0.55 * up;
	p.y -= aside * h * 0.62;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(p, 1.0)).xyz;
	float pick = floor(l.y * 3.999);
	UV = cells.x > cells.y ? vec2((pick + side * 0.984 + 0.008) / cells.x, 1.0 - up) : vec2(side, (pick + (1.0 - up) * 0.98 + 0.01) / cells.y);
	// light: worked out at the corners, a blade is no wider than a dot
	float free = sun_free(p, max(p.y - foot.y, 0.0) + 0.10);
	vec3 look = normalize(p - eye);
	float through = pow(max(dot(look, sun_to), 0.0), 3.0);     // against the light it glows
	float open = mix(mix(0.44, 1.0, up), 0.80, even);
	vec3 tone = mix(mix(gold, red, smoothstep(0.35, 0.85, g.g + (l.x - 0.5) * 0.35)), green, smoothstep(0.25, 0.8, g.b));
	tone *= 0.90 + 0.20 * l.x + 0.16 * wave * up;
	vec3 sun = sun_light * free * (mix(0.30 + 0.55 * sun_to.y, 1.0, 0.35) * open + through * vec3(0.62, 0.52, 0.32) * up * (1.0 - 0.6 * even));
	body = tone * (from_sky(vec3(0.0, 0.75, 0.0)) * open + sun + from_fire(p, vec3(0.0, 1.0, 0.0)) * open);
	float dist = length(p - eye);
	vec3 c = air + air_glow * pow(max(dot(look, sun_to), 0.0), 4.0);
	float f = 1.0 - exp(-pow(dist / haze.x, haze.y));
	float low = haze.z * (1.0 - exp(-dist * 0.006)) * smoothstep(haze.w, haze.w * 0.25 - 4.0, p.y);
	haze_ = vec4(c, 1.0 - (1.0 - f) * (1.0 - low));
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.40) {
		discard;
	}
	ALBEDO = mix(c.rgb * body, haze_.rgb, haze_.a);
	ALPHA = 1.0;
}
