// Dough: soft skin, light that sinks in a little, and finger marks that move with it.
// UV: its picture, which stretches and folds with it (alpha: how high its lumps stand). UV2: the finger marks. COLOR.r: how thick it is there.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
#include "res://dough/dough.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D marks : filter_linear, repeat_disable;
uniform vec3 held_at = vec3(0.0);
uniform float sag = 0.0;
uniform float hang = 1.3;
uniform vec2 whirl = vec2(0.0);         // whirled on two fists: how far round it is, how fast, 0 to 1
uniform float fists = 0.0;              // it lies on both, so far from its middle, side by side
uniform float kneaded = 0.0;            // 0 rough and shaggy .. 1 smooth and springy
uniform float flour = 0.35;             // how much dry flour sticks to it

uniform float wet = 0.0;                // 1 it shines and runs
uniform float dry = 0.0;                // 1 it cracks, at the edge first
uniform float puff = 0.0;               // 1 full of air

uniform vec4 speck_0 = vec4(0.0);       // what else is kneaded into it: colour, how much
uniform vec4 speck_1 = vec4(0.0);
uniform float coarse_0 = 46.0;          // and how many there could be side by side
uniform float coarse_1 = 46.0;

uniform float swap = 0.0;               // how far its picture, laid on anew, has taken over

uniform float low = 0.0;                // it has just come out of the crumbs in the trough: it rises through them

uniform vec4 line = vec4(0.0);          // where a knife waits or goes in: square to it, how far out, 1 + how deep

uniform float plies = 1.0;              // a folded sheet: so many layers show at its edge
uniform vec4 crop = vec4(0.0);          // the knife slices noodles off it: square to the cut, how far out that is, 1. What is beyond is gone

uniform float aimed = 0.0;               // 1 a hand points at it

varying vec2 anew;
varying vec2 lies;
varying float up_;                      // 0 on the table .. 1 its top

void vertex() {
	anew = CUSTOM0.xy;
	lies = VERTEX.xz;
	up_ = VERTEX.y / max(COLOR.r * 0.04, 0.001);
	VERTEX.y -= VERTEX.y * 0.25 * min(low, 1.0) + 0.018 * max(low - 1.0, 0.0);
	if (line.w > 1.0) {                       // it gives way beside the blade
		float s = (dot(VERTEX.xz, line.xy) - line.z) / 0.011;
		VERTEX.y *= 1.0 - 0.75 * (line.w - 1.0) * exp(-s * s);
	}
	if (whirl.x != 0.0) {
		float c = cos(whirl.x);
		float s = sin(whirl.x);
		VERTEX.xz = vec2(VERTEX.x * c + VERTEX.z * s, VERTEX.z * c - VERTEX.x * s);
		NORMAL.xz = vec2(NORMAL.x * c + NORMAL.z * s, NORMAL.z * c - NORMAL.x * s);
	}
	vec2 o = VERTEX.xz - held_at.xz;
	o.x -= clamp(o.x, -fists, fists);
	float d = length(o);
	float flies = whirl.y * d * d * 1.3 * sin(atan(o.y, o.x) * 3.0 + TIME * 9.0);
	float bow = 2.0 * hang * sag;             // lifted, the rest hangs down: bent as round as this, and once it points down, straight
	if (bow > 0.02 && d > 0.0001) {
		float turn = min(bow * d, 1.42);
		float rest = d - turn / bow;
		vec2 out_ = o / d;
		float go = sin(turn) / bow + rest * cos(turn) - d + VERTEX.y * sin(turn);
		VERTEX.y = VERTEX.y * cos(turn) - (1.0 - cos(turn)) / bow - rest * sin(turn);
		VERTEX.xz += out_ * go;
		NORMAL = normalize(NORMAL * mix(1.0, cos(turn), abs(NORMAL.y)) + vec3(out_.x, 0.0, out_.y) * sin(turn) * NORMAL.y);
	}
	VERTEX.y += flies;                        // its edge flaps
}

vec4 skin(vec2 a, vec2 b) {
	vec4 p = texture(paint, a);
	if (swap > 0.0) {
		p = mix(p, texture(paint, b), swap);
	}
	return p;
}

vec3 specked(vec3 c, vec2 a, vec2 b, vec4 s, float seed, float fine) {
	float on = bits(a, s.a, seed, fine);
	if (swap > 0.0) {
		on = mix(on, bits(b, s.a, seed, fine), swap);
	}
	return mix(c, s.rgb * 0.85, on * 0.9);
}

void fragment() {
	if (crop.w > 0.5 && dot(lies, crop.xy) > crop.z) {
		discard;
	}
	vec4 p = skin(UV, anew);
	float rough = (1.0 - kneaded) * (1.0 - 0.7 * puff) * (1.0 - 0.6 * wet);
	const float w = 3.0 / 256.0;
	float lx = skin(UV + vec2(w, 0.0), anew + vec2(w, 0.0)).a - skin(UV - vec2(w, 0.0), anew - vec2(w, 0.0)).a;
	float ly = skin(UV + vec2(0.0, w), anew + vec2(0.0, w)).a - skin(UV - vec2(0.0, w), anew - vec2(0.0, w)).a;
	const float e = 1.0 / 72.0;
	float m = texture(marks, UV2).r;
	float mx = texture(marks, UV2 + vec2(e, 0.0)).r - texture(marks, UV2 - vec2(e, 0.0)).r;
	float my = texture(marks, UV2 + vec2(0.0, e)).r - texture(marks, UV2 - vec2(0.0, e)).r;
	vec3 c = dough_skin(p, kneaded, flour, smoothstep(0.0, 0.6, NORMAL.y));
	c = mix(c, c * vec3(0.72, 0.60, 0.48), smoothstep(0.05, 0.9, m) * 0.75);
	c *= mix(0.86, 1.0, COLOR.r);             // a thin sheet lets the wood show through
	if (speck_0.a > 0.0) {
		c = specked(c, UV, anew, speck_0, 0.0, coarse_0);
	}
	if (speck_1.a > 0.0) {
		c = specked(c, UV, anew, speck_1, 17.3, coarse_1);
	}
	if (puff > 0.02) {                        // blisters, and small holes where some have burst
		float b = skin(UV * 1.9 + 0.31, anew * 1.9 + 0.31).a;
		c = mix(c, c * 1.10, puff * 0.6);
		c *= 1.0 - 0.42 * puff * smoothstep(0.66, 0.84, b) + 0.10 * puff * smoothstep(0.45, 0.62, b);
	}
	float split = dry * smoothstep(0.55, 1.0, COLOR.a) * smoothstep(0.50, 0.30, texture(paint, UV * 1.7).a);
	c = mix(c, c * vec3(0.62, 0.50, 0.38), 0.75 * split);
	if (plies > 1.3) {
		float ply = abs(fract(up_ * plies) - 0.5) * 2.0;
		c *= 1.0 - 0.42 * smoothstep(0.62, 0.95, ply) * smoothstep(0.80, 0.45, (vec4(NORMAL, 0.0) * VIEW_MATRIX).y) * step(0.06, up_);
	}
	c *= 1.0 - 0.16 * wet;
	if (line.w > 0.5) {
		c *= 1.0 - (0.45 + 0.4 * (line.w - 1.0)) * smoothstep(0.0016 + 0.002 * (line.w - 1.0), 0.0006, abs(dot(lies, line.xy) - line.z));
	}
	ALBEDO = c;
	EMISSION = c * vec3(1.0, 0.88, 0.70) * 0.11 * aimed;
	ROUGHNESS = mix(0.55, 0.20, wet);
	SPECULAR = 0.12 + 0.18 * kneaded + 0.35 * wet;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(mx, 0.0, my, 0.0)).xyz * 2.2 - (VIEW_MATRIX * MODEL_MATRIX * vec4(lx, 0.0, ly, 0.0)).xyz * (0.25 + 1.5 * rough));
	ALBEDO *= rounded((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
}
