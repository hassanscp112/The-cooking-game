// Falafel: outside a rough crust that gets golden, brown and black by itself, inside soft crumbs in the colour of its mix.
// It takes the same numbers as cutting/food.gdshader, so that knife, pan and coals treat it like any other food.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://cooking/browning.gdshaderinc"

uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform vec3 colour : source_color = vec3(0.60, 0.60, 0.34);
uniform float seed = 0.0;
uniform float ragged = 0.0;             // 0: it holds .. 1: it is about to fall apart
uniform float gone = 0.0;               // what is eaten of it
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
	p = p * 230.0 + seed;
	float a = sin(p.x + 1.3 * sin(p.z * 1.1)) * sin(p.z * 0.9 + sin(p.y * 1.4 + 1.0)) * cos(p.y * 1.2 + seed);
	p *= 2.3;
	return a + 0.45 * sin(p.x + p.y * 0.6) * sin(p.z - p.y * 0.8 + 2.0);
}

void vertex() {
	place = VERTEX + middle;
	way = NORMAL;
	vec3 out_ = normalize(place - vec3(0.0, 0.009, 0.0) + 1e-5);      // every point of a cut edge moves the same way on both sides
	bump = lumps(place);
	VERTEX += out_ * (bump * mix(0.0013, 0.0022, ragged) + 0.0011 * cooked - 0.0008 * over);
	if (gape != 0.0) {
		float up = max(dot(place, edge.xyz) - edge.w, 0.0);
		VERTEX += blade.xyz * min(up * gape, gape_most);
	}
}

// the picture's grey crumbs, laid on from three sides
float crumbs(vec2 tile, vec3 p, vec3 n) {
	vec3 a = abs(n);
	vec2 q = a.y > max(a.x, a.z) ? p.xz : a.x > a.z ? p.zy : p.xy;
	return texture(paint, (tile + fract(q * 34.0 + seed * 0.37) * 47.0 + 0.5) / 256.0).r;
}

void fragment() {
	bool cut = UV.x < -0.5;
	vec3 n = normalize(way);
	float fine = crumbs(vec2(2.0, 206.0), place, n);
	float rough = crumbs(vec2(54.0, 206.0), place.yzx, n.yzx);
	vec3 raw = mix(colour, vec3(dot(colour, vec3(0.3, 0.6, 0.1))), 0.12);
	vec3 c = raw * (0.74 + 0.44 * fine);
	c = mix(c, colour * vec3(1.30, 1.18, 1.05), step(0.80, fine) * 0.50);              // bits of chickpea
	c = mix(c, colour * vec3(0.36, 0.55, 0.30), (1.0 - step(0.16, rough)) * 0.50);     // and of green leaves
	c *= 0.90 + 0.16 * clamp(bump, -1.0, 1.0);
	float shine = wet;
	if (cut) {
		c *= mix(0.92, 1.16, cooked);                         // done it is light and loose, raw it is a paste
		c = mix(c, c * vec3(0.90, 0.80, 0.62), over);
		vec3 q = place - vec3(0.0, 0.009, 0.0);               // the crust seen from the side
		float in_ = length(q * vec3(1.0, 2.15, 1.0)) / 0.0215;
		float b = max(max(brown_to.y, brown_from.y), max(brown_to.x, brown_from.x));
		c = seared ? mix(c, browned(c, b, rough), smoothstep(0.90, 0.97, in_)) : c;
		shine = max(shine, 0.16 * (1.0 - cooked));
	} else {
		if (cooked < 0.3) {
			shine = max(shine, 0.10);
		}
		if (seared) {
			vec3 q = n * sides;
			vec3 much = q * q;
			float b = dot(much, mix(brown_from, brown_to, step(vec3(0.0), q)));
			float grain = clamp(rough * 0.75 + 0.22 * bump + 0.12, 0.0, 1.0);          // the ridges first
			c = browned(c * vec3(1.05, 0.95, 0.80), b, grain);
			c *= mix(1.0, 0.62 + 0.62 * smoothstep(0.15, 0.65, rough), smoothstep(0.1, 0.4, b));      // crackled: dark in the cracks
			c += vec3(0.020, 0.016, 0.013) * smoothstep(0.35, 0.8, rough) * smoothstep(0.85, 1.1, b);  // and even coal has a face
			shine = max(shine * (1.0 - smoothstep(0.05, 0.4, b)), glaze(b, wet) * 0.5 * rough);
		}
	}
	if (dot(mark.xyz, mark.xyz) > 0.1) {
		float off = dot(place, mark.xyz) - mark.w;
		c = mix(c, vec3(1.0, 0.90, 0.68), (1.0 - smoothstep(0.75, 1.35, abs(off) / max(fwidth(off), 0.0002))) * 0.8);
	}
	ALBEDO = c * (1.0 - 0.15 * wet);
	SPECULAR = 0.5 * shine;
	ROUGHNESS = 0.5;
	IRRADIANCE = vec4(warmth, 1.0);
}
