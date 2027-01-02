shader_type spatial;
render_mode fog_disabled, specular_disabled, cull_disabled, shadows_disabled;
#include "res://tests/globe/world.gdshaderinc"
// The far trees of the deep wood: each a picture that always faces the eye, seen from the side, from a little above or from high above. 625 places a hectare, 7 of 10 taken.
// Which tree stands where is worked out of the number of its place, here and in forest.gd by the same sum, so nothing is kept in memory and the whole trees near by stand in the same spots.
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform sampler2D sheet_normal : filter_nearest_mipmap, repeat_disable;
uniform ivec2 zero_four;                                       // where the engine's zero lies, in steps of 4 m
uniform vec3 forms[3];                                         // each kind: how many metres its picture is wide, how high its middle lies, 0
uniform float full = 90.0;                                     // up to here whole trees stand (forest.gd), from 0.75 of it on they begin to go
uniform float many = 0.696;
uniform float lit = 0.66;                                      // leaves throw shade on each other. The whole trees show that, a picture only has this share of the sun
varying flat float there;
varying flat float much;
varying flat float near_;
varying flat vec3 luck_;
varying flat vec3 side_;
varying flat vec3 up_;
varying flat float share_;                                     // how much of the next picture, the one from higher up
varying vec2 uv_;
varying flat vec2 first_;
varying vec3 flat_at;

uint mixed(uint x) {
	x ^= x >> 16u; x *= 0x7feb352du; x ^= x >> 15u; x *= 0x846ca68bu; x ^= x >> 16u;
	return x;
}

/// of 64 trees 48 end first, then 12, 3 and the last
float ends_(float rank, float luck) {
	return rank < 0.5 ? mix(4000.0, 6000.0, luck) : rank < 1.5 ? mix(2400.0, 3800.0, luck) : rank < 2.5 ? mix(1200.0, 2200.0, luck) : mix(560.0, 1000.0, luck);
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 i = floor(INSTANCE_CUSTOM.xy * 31.0 + 0.5);
	float gap = size / 32.0;                                   // 4, 8, 16 or 32 m
	ivec2 cell = ivec2(round(MODEL_MATRIX[3].xz / 4.0 + i * gap / 4.0));
	ivec2 on_map = zero_four + cell;
	on_map.x = (on_map.x % 75000 + 75000) % 75000;
	uint h = mixed(uint(on_map.x) * 73856093u ^ uint(on_map.y + 80000) * 19349663u);
	vec4 luck = vec4(float(h & 255u), float((h >> 8u) & 255u), float((h >> 16u) & 255u), float((h >> 24u) & 255u)) / 255.0;
	float rank = all(equal(on_map % 8, ivec2(0))) ? 0.0 : all(equal(on_map % 4, ivec2(0))) ? 1.0 : all(equal(on_map % 2, ivec2(0))) ? 2.0 : 3.0;
	vec2 p = vec2(cell) * 4.0 + (luck.xy - 0.5) * 3.4;
	float d = away(p);
	vec4 b;
	vec2 rise;
	float y = height_at(p, d / 40.0, b, rise);
	float end = ends_(rank, luck.z);
	much = 1.0 - goes(end * 0.80, end, d);
	near_ = 1.0 - goes(full * 0.75, full, d);
	there = (luck.w < many && y > 3.5 && y < b.b - 15.0 && distance(p, clearing.xy) > clearing.z && much > 0.0 && near_ < 1.0) ? 1.0 : 0.0;
	int kind = int(min(floor(fract(luck.w * 7.13) * 3.0), 2.0));
	float big = rank < 1.5 ? 1.0 : 0.0;
	vec2 form = vec2(mix(0.56, 0.72, luck.z) + 0.14 * big, mix(0.82, 1.02, fract(luck.z * 5.7)) + 0.10 * big) * (kind == 1 ? 1.25 : 1.0);
	vec3 mid = vec3(p.x, y + forms[kind].y * form.y, p.y);
	vec3 to = vec3(MAIN_CAM_INV_VIEW_MATRIX[3].x, MAIN_CAM_INV_VIEW_MATRIX[3].y + drop(p - MAIN_CAM_INV_VIEW_MATRIX[3].xz), MAIN_CAM_INV_VIEW_MATRIX[3].z) - mid;
	vec3 way = normalize(to);
	side_ = normalize(vec3(way.z, 0.0, -way.x) + vec3(1e-5, 0.0, 0.0));
	up_ = cross(way, side_);
	float steps = clamp(asin(clamp(way.y, 0.0, 1.0)) / 0.4363, 0.0, 1.999);      // pictures from 0, 25 and 50 degrees up
	float row = min(floor(steps), 1.0);
	share_ = steps - row;
	first_ = vec2(float(kind) * 4.0 + floor(luck.x * 3.99), row);
	uv_ = UV;
	luck_ = vec3(luck.zx, fract(luck.w * 91.7));
	vec3 v = (side_ * VERTEX.x * form.x + up_ * (VERTEX.y - 0.5) * form.y) * forms[kind].x * there;
	flat_at = mid + v;
	vec3 w = flat_at;
	w.y -= drop(w.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz);
	if (there < 0.5) {
		w = vec3(0.0, -1e5, 0.0);
	}
	VERTEX = (w - MODEL_MATRIX[3].xyz) / vec3(size, 1.0, size);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 at = FRAGCOORD.xy + floor(luck_.xy * 64.0);
	if (!dotted(at, much, true) || !dotted(at, near_, false)) {
		discard;
	}
	vec2 cell = first_ + vec2(0.0, dotted(at + 17.0, smoothstep(0.2, 0.8, share_), true) ? 1.0 : 0.0);
	vec2 uv = (clamp(uv_, 0.004, 0.996) + cell) / vec2(12.0, 3.0);
	vec4 c = textureGrad(sheet, uv, dFdx(uv_) / vec2(12.0, 3.0), dFdy(uv_) / vec2(12.0, 3.0));
	if (c.a < 0.45) {
		discard;
	}
	vec3 m = textureGrad(sheet_normal, uv, dFdx(uv_) / vec2(12.0, 3.0), dFdy(uv_) / vec2(12.0, 3.0)).rgb / c.a * 2.0 - 1.0;
	vec3 n = normalize(side_ * m.x + up_ * m.y + cross(side_, up_) * m.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float calm = 1.0 - 0.6 * smoothstep(250.0, 1200.0, distance(flat_at, eye));      // a tree of two dots must not glitter
	ALBEDO = as_written(clamp(c.rgb / c.a * (1.0 + (luck_.z - 0.5) * 0.5 * calm), 0.0, 1.0));
	ROUGHNESS = 1.0;
	vec3 way = normalize(flat_at - CAMERA_POSITION_WORLD);
	FOG = vec4(as_written(sky_colour(vec3(way.x, 0.0, way.z))), hazy(CAMERA_POSITION_WORLD, flat_at));
}

void light() {
	float way_ = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += clamp(way_ * 0.65 + 0.35, 0.0, 1.0) * lit * LIGHT_COLOR / PI;
}
