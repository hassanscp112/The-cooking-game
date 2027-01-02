shader_type spatial;
// The water near by, where it really lies: brooks, ponds, the sea. Further out the ground itself is painted as water, in the very same colour.
render_mode world_vertex_coords, unshaded, fog_disabled, cull_back, shadows_disabled;
#define LAND
#include "res://grey.gdshaderinc"
uniform float wide = 1.0;
uniform vec3 hole = vec3(0.0);
varying vec2 map_at;
varying highp vec3 at;

void vertex() {
	vec2 p = round((VERTEX.xz + g_zero) / wide) * wide;
	vec2 e = abs(p - g_zero - g_eye.xz) / (wide * 96.0);
	p -= mod(p, 2.0 * wide) * clamp((max(e.x, e.y) - 0.70) / 0.21, 0.0, 1.0);
	float h = 0.0;
	float n = 0.0;
	vec2 c = floor(p / 2.0) * 2.0;
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(float(i & 1), float(i >> 1));
		float l = level_of(c + o * 2.0);
		vec2 f = (p - c) / 2.0;
		float w = (o.x > 0.5 ? f.x : 1.0 - f.x) * (o.y > 0.5 ? f.y : 1.0 - f.y);
		if (l > -99.0 && w > 0.001) { h += l * w; n += w; }
	}
	h = n > 0.0 ? h / n : near_h(p) - 2.5;
	float k = on_land(p);
	if (k < 1.0) h = cover_far(p).x > 0.5 ? height_of(p) + 0.02 : height_of(p) - 1.0;
	map_at = p;
	VERTEX = vec3(p.x - g_zero.x, h - drop(p - g_zero - g_eye.xz), p.y - g_zero.y);
	at = VERTEX;
}

void fragment() {
	if (hole.z > 0.0 && max(abs(map_at.x - hole.x), abs(map_at.y - hole.y)) < hole.z) discard;
	float d = length(at - g_eye);
	if (d > 345.0) discard;
	float lit = mix(1.0, 0.75, roof_of(map_at, 0.0).g * g_trees);
	vec3 c = water_col(map_at, at, lit);
	float deep = at.y + drop(at.xz - g_eye.xz) - height_of(map_at);
	c = mix(c, vec3(0.34) * (g_amb + g_sun_col * 0.45) * lit, exp(-max(deep, 0.0) * 4.5) * 0.75 * (1.0 - smoothstep(60.0, 220.0, d)));
	vec4 f = haze(at);
	ALBEDO = mix(c, f.rgb, f.a);
}
