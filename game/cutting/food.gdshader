// Food that can be cut anywhere. The skin is a painted picture as on everything else; a cut face is painted by place:
// where it sat in the whole vegetable decides what it shows, so every cut at every angle shows the right inside.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://cooking/browning.gdshaderinc"

uniform sampler2D paint : source_color, filter_nearest, repeat_disable;     // upper half: skin. Below left: the inside
uniform vec3 spine[16];                 // the middle of the food and its width, from one end to the other
uniform vec2 ends = vec2(0.0, 1.0);
uniform vec2 wide = vec2(1.0);          // not round: wider this way, flatter that way
uniform bool lies = false;              // the spine runs along Z, not up
uniform bool profile = false;           // the inside is a picture of the middle, by distance from the axis and height
uniform float leaf = 9.0;               // green stalk from here on
uniform float dots = 128.0;             // how wide the picture of the inside is
uniform float juice = 0.3;

uniform vec3 middle = vec3(0.0);        // this piece's own zero point in the whole food
uniform float cooked = 0.0;             // 0 raw .. 1 done
uniform vec3 done_tint : source_color = vec3(0.86, 0.72, 0.46);
uniform float browns = 0.0;             // 0: done is a deeper raw colour .. 1: the raw colour is gone, dark and light parts get their own
uniform vec3 done_dark : source_color = vec3(0.36, 0.22, 0.14);
uniform vec3 done_light : source_color = vec3(0.80, 0.66, 0.50);
uniform bool seared = false;            // it has been in a pan or over a fire: each side of its box is as brown as it got there
uniform mat3 sides = mat3(1.0);         // how that box lies in it
uniform vec3 brown_to = vec3(0.0);      // the sides that look along the box's axes
uniform vec3 brown_from = vec3(0.0);    // and the other three
uniform float over = 0.0;               // 0: just done .. 1: cooked far too long
uniform vec3 over_tint : source_color = vec3(0.97, 0.95, 0.90);
uniform float over_pale = 0.45;         // how much of its colour is gone by then
uniform float over_lift = 1.12;         // and how light the rest is
uniform float wet = 0.0;
uniform vec3 warmth = vec3(0.40, 0.205, 0.085);                                // light in the shade. The night's own is blue, and blue fat looks like tin
// a cut that is being made: everything above the blade's edge gives way to its side
uniform vec4 blade = vec4(0.0);         // normal of the cut, pointing to this piece's side; w: where the cut is
uniform vec4 edge = vec4(0.0);          // the way up from the edge; w: how high the edge is
uniform float gape = 0.0;               // metres for every metre above the edge
uniform float gape_most = 0.004;

uniform vec4 mark = vec4(0.0);          // where the next cut will go: normal, and where along it

varying vec3 place;
varying vec3 way;

void vertex() {
	place = VERTEX + middle;
	way = NORMAL;
	VERTEX *= 1.0 - 0.05 * over;                            // soft and slumped: its edges are not straight any more
	VERTEX += (sin(place.yzx * 260.0 + place.zxy * 170.0) + 0.6 * sin(place.zxy * 610.0)) * 0.0011 * over;
	if (gape != 0.0) {
		float up = max(dot(place, edge.xyz) - edge.w, 0.0);
		VERTEX += blade.xyz * min(up * gape, gape_most);
	}
}

vec3 inside(vec3 p) {
	vec2 q = lies ? p.xy : p.xz;
	float along = lies ? p.z : p.y;
	float t = clamp((along - ends.x) / (ends.y - ends.x), 0.0, 1.0) * 15.0;
	int i = int(min(t, 14.0));
	vec3 s = mix(spine[i], spine[i + 1], t - float(i));
	vec2 r = (q - s.xy) / (s.z * wide);
	vec2 at;
	if (profile) {
		at = vec2(length(r), clamp((0.062 - p.y / 1.28) / 0.064, 0.0, 1.0)) * 0.98 + 0.01;
		at *= dots;
	} else {
		r *= 1.0 + 0.035 * sin(along * 200.0) + 0.02 * sin(along * 480.0 + 1.0);       // nothing grows perfectly straight
		at = clamp(r / 1.06 * 0.5 + 0.5, 0.01, 0.99) * dots;
	}
	return texture(paint, (at + vec2(0.0, 128.0)) / 256.0).rgb;
}

void fragment() {
	vec3 c;
	float shine = wet;
	if (UV.x < -0.5) {
		c = lies && place.z > leaf ? texture(paint, vec2(0.62, 0.62)).rgb * 1.3 : inside(place);
		shine = max(shine, juice);
	} else {
		c = texture(paint, UV).rgb;
	}
	vec3 done = mix(done_dark, done_light, smoothstep(0.02, 0.70, dot(c, vec3(0.45, 0.35, 0.20))));
	c = mix(c, mix(c * done_tint, done * (UV.x < -0.5 ? 1.1 : 1.0), browns), cooked);
	c = mix(c, mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * over_lift, over_pale) * over_tint, over);
	if (seared) {
		vec3 q = normalize(way) * sides;                      // seen from its box
		vec3 much = q * q;
		float b = dot(much, mix(brown_from, brown_to, step(vec3(0.0), q)));
		vec3 spot = floor(place * 260.0);                     // it browns in specks, and first on its ridges
		float grain = fract(sin(dot(spot, vec3(12.99, 78.23, 37.72))) * 43758.55) * 0.55 + dot(c, vec3(0.3, 0.5, 0.2)) * 0.45;
		c = browned(c, b, grain);
		shine = max(shine * (1.0 - smoothstep(0.05, 0.4, b)), glaze(b, wet) * 0.8);
	}
	if (dot(mark.xyz, mark.xyz) > 0.1) {
		float off = dot(place, mark.xyz) - mark.w;
		float line = 1.0 - smoothstep(0.75, 1.35, abs(off) / max(fwidth(off), 0.0002));      // a dot or two of the picture wide, near or far
		c = mix(c, vec3(1.0, 0.90, 0.68), line * 0.8);
	}
	ALBEDO = c * (1.0 - 0.18 * wet);
	SPECULAR = 0.5 * shine * (1.0 - 0.7 * browns);           // meat: a broad white shine on a slab makes it look pale pink like ham, and that must never be in here
	ROUGHNESS = 0.42;
	IRRADIANCE = vec4(warmth, 1.0);
}
