// All pieces of one food on a pizza, drawn at once. Each stays the piece it was cut into: it rises with the dough, the cheese runs around
// its foot and never over it, and it browns where it stands. How it looks inside is cutting/food.gdshader's way of painting by place.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

#include "pizza.gdshaderinc"
uniform bool plain = false;             // an ordinary painted thing, not something that takes a knife
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform vec3 spine[16];
uniform vec2 ends = vec2(0.0, 1.0);
uniform vec2 wide = vec2(1.0);
uniform bool lies = false;
uniform bool profile = false;
uniform float leaf = 9.0;
uniform float juice = 0.3;
uniform vec3 done_tint : source_color = vec3(0.86, 0.72, 0.46);
uniform float browns = 0.0;
uniform vec3 done_dark : source_color = vec3(0.36, 0.22, 0.14);
uniform vec3 done_light : source_color = vec3(0.80, 0.66, 0.50);
uniform float round_ = 0.15;            // how wide the pizza is, metres from its middle
uniform float sag = 0.0;
uniform vec3 held_at = vec3(0.0);
varying vec3 place;
varying vec3 at;
varying vec3 now;                       // brown, melt, how done it was when it was put there
varying float high;                     // how far up on the piece, 0..1

void vertex() {
	place = CUSTOM0.xyz;
	vec2 before = floor(UV2 * 0.5) / 80.0;                             // brown and melt of the place when this was laid there
	vec2 uv2 = UV2 - floor(UV2 * 0.5) * 2.0;
	vec2 spot = (uv2 - 0.5) * 0.42;
	vec4 s = baked_at(vec2(atan(spot.y, spot.x) / TAU, length(spot) / round_));
	now = vec3(max(0.0, s.r * 1.25 - before.x * 1.15 - step(0.01, before.x) * 0.05), max(0.0, s.g - before.y) / max(0.05, 1.0 - before.y), COLOR.b);
	float top = COLOR.g * 60.0;                                       // millimetres from the dough to its highest point
	if (frozen) {
		high = clamp((VERTEX.y - COLOR.r * 0.06) * 1000.0 / max(top, 1.0), 0.0, 1.0);
	} else {
	high = clamp(VERTEX.y * 1000.0 / max(top, 1.0), 0.0, 1.0);
	VERTEX.xz = mix(VERTEX.xz, spot, 0.10 * now.y);                      // it shrinks a little
	float molten = stands(uv2, s.g);
	VERTEX.y += (COLOR.r * 40.0 * smoothstep(0.0, 1.0, s.b) + max(0.0, molten + 1.6 - top)) * 0.001;
	}
	float d = distance(VERTEX.xz, held_at.xz);
	VERTEX.y -= sag * d * d;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 inside(vec3 p) {
	vec2 q = lies ? p.xy : p.xz;
	float along = lies ? p.z : p.y;
	float t = clamp((along - ends.x) / (ends.y - ends.x), 0.0, 1.0) * 15.0;
	int i = int(min(t, 14.0));
	vec3 s = mix(spine[i], spine[i + 1], t - float(i));
	vec2 r = (q - s.xy) / (s.z * wide);
	vec2 a;
	if (profile) {
		a = vec2(length(r), clamp((0.062 - p.y / 1.28) / 0.064, 0.0, 1.0)) * 0.98 + 0.01;
		a *= 96.0;
	} else {
		r *= 1.0 + 0.035 * sin(along * 200.0) + 0.02 * sin(along * 480.0 + 1.0);
		a = clamp(r / 1.06 * 0.5 + 0.5, 0.01, 0.99) * (lies && leaf < 1.0 ? 96.0 : 128.0);
	}
	return texture(paint, (a + vec2(0.0, 128.0)) / 256.0).rgb;
}

void fragment() {
	vec3 c;
	bool cut = !plain && UV.x < -0.5;
	if (plain) {
		c = texture(paint, UV).rgb * tint;
	} else if (cut) {
		c = lies && place.z > leaf ? texture(paint, vec2(0.62, 0.62)).rgb * 1.3 : inside(place);
	} else {
		c = texture(paint, UV).rgb;
	}
	float cooked = max(now.z, smoothstep(0.05, 0.75, now.y));
	vec3 done = mix(done_dark, done_light, smoothstep(0.02, 0.70, dot(c, vec3(0.45, 0.35, 0.20))));
	c = mix(c, mix(c * done_tint, done * (cut ? 1.1 : 1.0), browns), cooked);
	vec3 way = abs(cross(dFdx(place), dFdy(place)));                                 // seen along the side that faces you, so nothing is stretched
	vec2 flat_ = way.x > way.y && way.x > way.z ? place.yz : way.y > way.z ? place.xz : place.xy;
	float speck = texture(spots, flat_ * 7.0 + 0.3).b;
	float wide_ = texture(spots, flat_ * 2.6 + 0.7).r;
	c *= mix(1.0, (0.72 + 0.50 * wide_) * (0.86 + 0.28 * speck), 0.5 + 0.5 * cooked);            // soft from the heat: no side is one flat colour
	float b = now.x * (0.30 + 0.40 * high * high + 0.42 * smoothstep(0.45, 0.95, speck));      // its upper edges and some freckles first, so it stays what it is
	b = min(b, max(0.62, now.x * 1.05 - 0.25));
	c = browned(c, b, speck);
	c = knifed(c, at);
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	float shine = max(juice * (cut ? 1.0 : 0.4), smoothstep(0.2, 0.7, now.y) * 0.8);
	vec3 damp = normalize(face + (vec3(speck, wide_, texture(spots, flat_ * 7.0 + 0.43).b) - 0.5) * 0.7);
	c = mix(c, vec3(1.0, 0.92, 0.80), mirrors(at, damp, CAMERA_POSITION_WORLD, 34.0) * 0.50 * shine * (1.0 - 0.7 * browns) * (1.0 - smoothstep(0.45, 0.85, b)));
	EMISSION = c * (oven_light(at, face, TIME) + hot_clay(face) * 0.30) + vec3(1.0, 0.66, 0.34) * oven_glint(at, face, CAMERA_POSITION_WORLD) * shine * 0.5;
	ALBEDO = c * mix(1.0, 0.25, min(1.0, burns * 1.2)) * mix(0.72, 1.0, smoothstep(0.0, 0.45, high));
	SPECULAR = 0.4 * shine * (1.0 - 0.7 * browns);
	ROUGHNESS = 0.42;
	IRRADIANCE = vec4(0.40, 0.24, 0.12, min(1.0, burns * 4.0));                          // in the oven its own light, outside the evening's
}
