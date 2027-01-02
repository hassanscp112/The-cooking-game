// Noodles, and the thick rope of dough they come from. Every strand is a flat ribbon that always faces you and is lit as if it were round.
// Drawn after the ink: something this thin would be all outline. The thick ones draw their own.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled, depth_draw_always, shadows_disabled;
#include "res://noodles/strand.gdshaderinc"
#include "res://dough/dough.gdshaderinc"

uniform float flat_ = 1.0;             // cut noodles are wider than thick
uniform vec3 colour : source_color = vec3(0.84, 0.76, 0.58);
uniform float flour = 0.0;             // dry flour on it
uniform float wet = 0.0;               // it shines
uniform float clear = 0.0;             // cooked: light goes through
uniform vec3 soup : source_color = vec3(0.6, 0.68, 0.66);
uniform float cloud = 0.3;             // of that soup
uniform vec2 brown = vec2(0.0);        // fried: golden where it lay on the iron, and at last dark. Its underside, its top
uniform float lit = 0.0;               // somebody aims at it
uniform float torn = 0.0;              // this share of the strands has snapped
uniform float gone = 0.0;              // eaten from the ends
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_enable;      // what dough looks like, for the thick ones
uniform float long_ = 1.0;             // metres
uniform float pale = 0.0;              // 1: made of rice, white and smooth, no dough
uniform float rolled = 0.0;            // how far it has been rolled over, radians

varying vec3 side_;
varying vec3 to_eye;
varying float across;
varying float seed;
varying float fried;
varying float shade;
varying float round_;
varying float deep;
varying float run;
varying float wide_px;
varying float stout;                   // metres, half of it

void vertex() {
	float t = place_of(UV.y);
	seed = COLOR.a;
	float n = floor(UV2.y + 0.5);
	float gap = step(fract(seed * 17.31), torn) * 0.10;
	float mid = abs(t - 0.5);
	vec3 o = COLOR.rgb * 2.0 - 1.0;
	vec3 d;
	vec4 q = strand(n, o, seed, t, d);
	vec3 p = (MODEL_MATRIX * vec4(q.xyz, 1.0)).xyz;
	d = mat3(MODEL_MATRIX) * d;
	fried = mix(brown.x, brown.y, smoothstep(0.004, 0.030, q.y));
	deep = q.w > -0.5 ? q.w : -1.0;
	vec3 eye = CAMERA_POSITION_WORLD - p;
	float far = max(length(eye), 0.05);
	to_eye = eye / far;
	if (deep > 0.0) {                                       // under the soup: seen through its top, which itself hides nothing it has drawn
		p.y += deep * 0.96 + 0.0022;
	}
	d = length(d) > 1e-6 ? normalize(d) : vec3(1.0, 0.0, 0.0);
	vec3 s = cross(d, to_eye);
	side_ = length(s) > 0.02 ? normalize(s) : normalize(cross(vec3(0.0, 1.0, 0.0), to_eye));
	float px = abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / far;      // small pixels for a metre
	float half_ = thick * 0.5 * mix(1.0, flat_, 0.6);
	wide_px = half_ * 2.0 * px;
	half_ *= body(t, seed);
	stout = half_;
	round_ = smoothstep(1.4, 3.6, wide_px);
	if (tip <= 0.0) {
		half_ = max(half_, 0.52 / px);                      // never thinner than one of them
	}
	half_ *= step(n + 0.5, drawn) * step(gap, mid) * step(-5.0, q.w);
	across = UV.x;
	shade = mix(clamp(0.62 + 0.38 * dot(o, to_eye) + 0.10 * o.y, 0.0, 1.0), 1.0, own);
	run = t;
	VERTEX = p + side_ * UV.x * half_;
	NORMAL = to_eye;
}

void fragment() {
	float x = across * mix(0.35, 0.985, round_);
	vec3 n = normalize(side_ * x + to_eye * sqrt(max(1.0 - x * x, 0.0)));
	vec3 c = colour * (0.90 + 0.20 * fract(seed * 91.7));     // no two are quite the same
	float fry = fried * (0.45 + 0.75 * smoothstep(0.25, 0.75, 0.5 + 0.5 * sin(run * 46.0 + seed * 61.0)) + 0.25 * fract(seed * 57.3));
	c = mix(c, vec3(0.74, 0.47, 0.17), smoothstep(0.10, 0.45, fry));
	c = mix(c, vec3(0.36, 0.17, 0.06), smoothstep(0.42, 0.85, fry));
	c = mix(c, vec3(0.05, 0.04, 0.035), smoothstep(0.85, 1.10, fry));
	float dust = flour * smoothstep(0.35, 0.75, fract(sin(floor(run * 60.0) * 12.9 + seed * 430.0) * 437.5));
	c = mix(c, vec3(0.74, 0.69, 0.58), dust * 0.55);
	float fat = smoothstep(5.0, 11.0, wide_px);
	if (fat > 0.0) {                                          // thick enough to see that it is dough
		vec4 p = texture(skin, vec2(run * long_, (asin(clamp(x, -1.0, 1.0)) + rolled) * max(stout, 0.004)) / 0.24 + seed);
		vec3 b = dough_skin(p, 0.85, 0.25 + 0.60 * flour, smoothstep(0.0, 0.6, n.y));
		c = mix(c, mix(b * (1.0 - 0.18 * bulge), c * (0.90 + 0.20 * smoothstep(0.2, 0.8, p.r)), pale), fat);
	}
	c *= mix(0.40, 1.0, shade);
	float rim = (1.0 - abs(across)) * stout / max(thick * 0.5, 0.0001) * wide_px * 0.5;       // small pixels from its edge
	c *= mix(1.0, 0.60, round_ * smoothstep(0.62, 1.0, abs(across)) * (1.0 - fat));      // a dark edge where one is wide enough to have one
	c *= mix(1.0, 0.22, fat * (1.0 - smoothstep(0.6, 1.3, rim)));
	float veil = 0.0;
	if (deep > 0.0) {
		veil = 1.0 - exp(-deep / mix(0.050, 0.012, clamp(cloud * 1.2, 0.0, 1.0)));
		if (veil > 0.90) {
			discard;
		}
		c = mix(c, mix(soup, c * (0.35 + soup * 1.6), 0.45), veil * 0.62);      // golden through a brown broth
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c;
	float above = 1.0 - step(0.0, deep) * 0.6;
	float glint = smoothstep(0.86, 0.99, dot(n, normalize(to_eye + vec3(0.0, 1.1, 0.0)))) * (0.35 + 0.65 * fract(seed * 31.0 + run * 3.0));
	EMISSION = lamp * glint * wet * 0.26 * above + c * (0.05 + 0.13 * clear) + c * lit * 0.9;
	ALPHA = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.55 + 0.45, 0.0, 1.0) / PI;
}
