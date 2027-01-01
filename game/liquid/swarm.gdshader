// Rice, lentils and peas in a soup, hundreds of them. Where each one is stands in the corners of the soup's own moving picture
// (dye.gdshader carries them along with the colours), so they go round with the ladle and well up where it boils. A small vessel
// has no such picture: there they only lie.
shader_type spatial;
render_mode cull_back, specular_disabled, ambient_light_disabled, depth_draw_always, shadows_disabled;      // drawn after the ink: so small they would be nothing but outline
uniform sampler2D dye : filter_nearest, repeat_disable;
uniform float moving_colour = 0.0;
uniform vec3 plain = vec3(0.6, 0.33, 0.09);
uniform float wide = 0.1;
uniform float flare = 0.0;
uniform float grains = 520.0;
uniform float roll = 0.0;                // how often they have come up and gone down again
uniform float up = 1.0;                  // what part of them the soup carries; the others lie at the bottom
uniform vec4 kinds[4];                   // rgb, and up to which share of all it is this one
uniform vec4 shapes[4];                  // half its length, height, width in metres, how uneven
uniform vec4 bends;                      // how much each of them is curled
uniform vec4 soaked;                     // 1: a crumb of something boiled soft. Full of soup, and hardly looks out of it
uniform vec4 beaks;                      // 1: a chickpea, with a beak and a furrow
uniform float even = 0.0;                 // where there is no picture: so many lie evenly, none in another
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
uniform float warmth = 0.0;
#include "res://liquid/wet.gdshaderinc"
#include "res://liquid/high.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying flat vec3 soup;
varying flat vec3 own;
varying vec3 ball;                       // where on a round one this is, and
varying flat float beak;                 // if it is a chickpea
varying flat float sodden;
varying float over;                      // metres above the soup

float chance(float a) {
	return fract(sin(a * 91.3458) * 4753.5453);
}

void vertex() {
	vec4 me = INSTANCE_CUSTOM;             // which dot of the picture is its place (2), which kind it is, and its own number
	vec4 k = textureLod(dye, me.xy, 0.0);
	float number = me.w / grains;
	float c1 = chance(number + 0.13);
	float c2 = chance(number + 0.57);
	float c3 = chance(number + 0.91);
	vec2 p = vec2(k.r * 255.0 * 256.0 + k.g * 255.0, k.b * 255.0 * 256.0 + k.a * 255.0) / 65535.0 * 2.0 - 1.0;
	float a = c1 * 6.2832;
	float r = sqrt(c2) * 0.93;
	if (even > 0.0) {
		a = me.w * 2.39996;
		r = sqrt((me.w + 0.6) / (even + 0.6)) * 0.90;
	}
	p = mix(vec2(cos(a), sin(a)) * r, p, moving_colour);
	// up it comes, drifts for a while and goes down again
	float f = fract(roll * (0.6 + 0.8 * c1) + c2 * 7.0);
	float there = smoothstep(0.0, 0.12, f) * (1.0 - smoothstep(0.84, 0.97, f)) * smoothstep(c3 * 0.9, c3 * 0.9 + 0.1, up);
	int which = me.z < kinds[0].a ? 0 : me.z < kinds[1].a ? 1 : me.z < kinds[2].a ? 2 : 3;
	vec4 s = shapes[which];
	vec3 half_ = s.xyz * mix(1.0, 0.55 + 0.9 * c3, s.w) * (0.88 + 0.24 * c2);
	a = c3 * 40.0 + roll * (c1 - 0.5) * 9.0 + turn * 0.02;
	float flat_ = 1.0 - 0.94 * min(bends[which], 1.0);          // strings and flakes lie on the soup
	float lean = (c2 - 0.5) * 1.1 * flat_;
	vec3 along = normalize(vec3(cos(a), lean, sin(a)));
	vec3 side = normalize(vec3(-sin(a), (c1 - 0.5) * 0.7 * flat_, cos(a)));
	vec3 high_ = normalize(cross(side, along));
	side = cross(along, high_);
	mat3 m = mat3(along, high_, side);
	float h = min(high(p), mix(0.5, lip, smoothstep(0.55, 0.93, length(p))));
	float dive = mix(-1.6 / flat_, 0.10 + 0.35 * (c1 - 0.3) + 0.9 * (1.0 - flat_), there);  // most of it stays under the soup
	sodden = soaked[which];
	dive = mix(dive, min(dive, -0.10 + 0.55 * (c1 - 0.5)), sodden);
	float bend = bends[which] * (c1 < 0.5 ? c1 * 1.3 - 1.0 : c1 * 1.3 - 0.3);
	vec3 o = VERTEX;
	ball = VERTEX;
	beak = beaks[which];
	o *= 1.0 + beak * (0.24 * smoothstep(0.80, 1.0, dot(normalize(o), vec3(1.0, 0.0, 0.0))) - 0.03);
	o.z *= mix(1.0, 0.30 + 0.75 * abs(sin(o.x * 2.6 + c3 * 9.0)), min(abs(bend) * 2.0, 1.0));      // torn, not cut
	o.z = o.z * half_.z + bend * half_.x * (o.x * o.x - 0.35 + 2.0 * (c2 - 0.5) * o.x * (1.0 - o.x * o.x));      // an arc, or an S
	o.y = o.y * half_.y + abs(bend) * half_.y * 1.5 * sin(o.x * 4.0 + c3 * 6.0);
	o.x *= half_.x * (1.0 - 0.25 * abs(bend));
	vec3 q = m * o;
	float rise = dive * half_.y;
	over = q.y + rise;
	p *= 1.0 + clamp(h, -0.4, 0.4) * flare;
	NORMAL = m * normalize(NORMAL / half_);
	VERTEX = there > 0.02 ? vec3(p.x, h, p.y) + (q + vec3(0.0, rise, 0.0)) / wide : vec3(0.0, -0.2, 0.0);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 c = mix(plain, textureLod(dye, p * 0.5 + 0.5, 0.0).rgb, moving_colour);
	soup = c * c * (0.6 + 0.4 * c);
	own = kinds[which].rgb * (0.86 + 0.30 * chance(number + 0.33));
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(n_);
	vec3 c = mix(own, own * soup * 2.2, mix(0.16, 0.42, sodden));                 // a coat of soup
	c = mix(c, mix(c, soup, 0.15) * 0.84, sodden);              // brighter it looks like popcorn, darker like grit
	if (beak > 0.5) {                                          // from its beak a furrow runs back over it
		vec3 b = normalize(ball);
		float furrow = (1.0 - smoothstep(0.04, 0.16, abs(b.z))) * smoothstep(-0.35, 0.35, b.x) * smoothstep(-0.2, 0.3, b.y);
		c *= 1.0 - 0.15 * furrow;
		c *= mix(vec3(1.0), vec3(0.90, 0.80, 0.62), smoothstep(0.90, 0.98, b.x));
	}
	float face = clamp(dot(n, v), 0.0, 1.0);
	c *= mix(0.50, 0.58, max(beak, sodden)) + mix(0.50, 0.42, max(beak, sodden)) * smoothstep(0.10, 0.62, face);           // its own thin dark edge
	c = mix(mix(soup, own, 0.22) * 0.62, c, smoothstep(-0.0004, 0.0009, over));
	vec4 m = mirror(n, v, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c;
	EMISSION = lamp * (m.x * 0.20 + m.y * 0.04 + m.z * 0.04) * (1.0 - 0.5 * sodden) + c * (vec3(0.20, 0.155, 0.105) + warmth);
	ALPHA = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0) * 1.1 / PI;
}
