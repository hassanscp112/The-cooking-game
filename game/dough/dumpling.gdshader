// A dumpling: a pinched bit of dough, matt and floury raw, plump and glossy when it is done, pale and frayed when it was in too long.
// It takes the same numbers as cutting/food.gdshader, so that knife, pan and coals treat it like any other food.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://cooking/browning.gdshaderinc"
#include "res://dough/dough.gdshaderinc"

uniform sampler2D paint : source_color, filter_nearest, repeat_enable;
uniform float seed = 0.0;
uniform float kneaded = 1.0;
uniform float puff = 0.0;
uniform vec4 speck_0 = vec4(0.0);
uniform vec4 speck_1 = vec4(0.0);
uniform float coarse_0 = 46.0;
uniform float coarse_1 = 46.0;
uniform vec3 middle = vec3(0.0);
uniform float cooked = 0.0;
uniform float over = 0.0;
uniform float wet = 0.0;
uniform bool seared = false;
uniform mat3 sides = mat3(1.0);
uniform vec3 brown_to = vec3(0.0);
uniform vec3 brown_from = vec3(0.0);
uniform vec4 blade = vec4(0.0);
uniform vec4 edge = vec4(0.0);
uniform float gape = 0.0;
uniform float gape_most = 0.004;
uniform vec4 mark = vec4(0.0);
uniform vec3 warmth = vec3(0.42, 0.25, 0.11);
varying vec3 place;
varying vec3 way;
varying float bump;

float lumps(vec3 p) {
	p = p * 126.0 + seed;
	return sin(p.x + 1.3 * sin(p.z * 0.8)) * sin(p.z * 0.7 + sin(p.y * 1.4 + 1.0)) * cos(p.y * 1.2 + seed);
}

void vertex() {
	place = VERTEX + middle;
	way = NORMAL;
	bump = lumps(place);
	vec3 mid = vec3(0.0, 0.012, 0.0);
	vec3 out_ = normalize((place - mid) * vec3(1.0, 1.0, 0.55) + 1e-5);      // every point of a cut edge moves the same way on both sides
	float swell = cooked * (0.22 + 0.12 * puff) + over * 0.16;
	VERTEX += (place - mid) * swell + out_ * bump * mix(0.0010, 0.0042, over);
	VERTEX *= 0.92 + 0.10 * sin(seed * 2.1);
	if (gape != 0.0) {
		float up = max(dot(place, edge.xyz) - edge.w, 0.0);
		VERTEX += blade.xyz * min(up * gape, gape_most);
	}
}

// the picture laid on from three sides
vec4 laid(vec3 p, vec3 n, float big) {
	vec3 a = abs(n);
	vec2 q = a.y > max(a.x, a.z) ? p.xz : a.x > a.z ? p.zy : p.xy;
	return texture(paint, q * big + seed * 0.37);
}

void fragment() {
	bool cut = UV.x < -0.5;
	vec3 n = normalize(way);
	vec4 p = laid(place, n, 7.0);
	vec4 fine = laid(place.zxy, n.zxy, 16.0);
	vec3 raw = dough_skin(p, kneaded, 0.30, 0.6) * 1.18;
	float grain = clamp(0.5 + (p.a - 0.5) * 0.9 + (fine.a - 0.5) * 0.9, 0.0, 1.0);
	vec3 boiled = vec3(0.90, 0.715, 0.435) * (0.92 + 0.13 * grain);           // done: lighter, a little like wax
	vec3 c = mix(raw, boiled, smoothstep(0.1, 0.95, cooked));
	c = mix(c, vec3(0.80, 0.74, 0.61) * (0.72 + 0.46 * fine.a), over * 0.9);
	vec2 q2 = place.xz * 5.0 + place.y * 3.0 + seed;
	if (speck_0.a > 0.0) {
		c = mix(c, speck_0.rgb * 0.85, bits(q2, speck_0.a, 0.0, coarse_0) * 0.9);
	}
	if (speck_1.a > 0.0) {
		c = mix(c, speck_1.rgb * 0.85, bits(q2, speck_1.a, 17.3, coarse_1) * 0.9);
	}
	float shine = max(wet * 0.8, 0.25 * cooked * (1.0 - over));
	if (cut) {
		c = mix(vec3(0.56, 0.44, 0.27), vec3(0.76, 0.67, 0.49), cooked) * (0.76 + 0.40 * fine.a);      // done it is loose and light inside, raw a paste
		c *= 1.0 - 0.35 * step(0.70, fine.a) * cooked * (0.4 + 0.6 * puff);                          // with little holes
		shine = wet * 0.4;
	} else {
		c *= 0.92 + 0.14 * clamp(bump, -1.0, 1.0);
		if (seared) {
			vec3 q = n * sides;
			vec3 much = q * q;
			float b = dot(much, mix(brown_from, brown_to, step(vec3(0.0), q)));
			c = browned(c, b, grain);
			shine = max(shine * (1.0 - smoothstep(0.05, 0.4, b)), glaze(b, wet) * 0.5);
		}
	}
	if (dot(mark.xyz, mark.xyz) > 0.1) {
		float off = dot(place, mark.xyz) - mark.w;
		c = mix(c, vec3(1.0, 0.90, 0.68), (1.0 - smoothstep(0.75, 1.35, abs(off) / max(fwidth(off), 0.0002))) * 0.8);
	}
	ALBEDO = c * (1.0 - 0.15 * wet);
	SPECULAR = 0.12 + 0.5 * shine;
	ROUGHNESS = mix(0.60, 0.32, clamp(shine, 0.0, 1.0));
	IRRADIANCE = vec4(warmth, 1.0);
}
