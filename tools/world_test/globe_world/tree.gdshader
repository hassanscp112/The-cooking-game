shader_type spatial;
render_mode fog_disabled, specular_disabled, cull_disabled;
#include "world.gdshaderinc"
// Trees of a square. Which ones stand here is worked out of the number of their place, so every square shares the same 256 and nothing is kept in memory.
// MODEL: 1 whole trees near by, 0 pictures of them further off. Where the one gives way to the other each dot of the screen shows one of the two, never none.
uniform bool model = false;
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform sampler2D sheet_normal : filter_nearest_mipmap, repeat_disable;
varying flat float there;
varying flat float much;
varying flat vec2 luck_;
varying vec3 flat_at;
varying flat vec3 side_;
varying vec3 stuff;

uint mixed(uint x) {
	x ^= x >> 16u; x *= 0x7feb352du; x ^= x >> 15u; x *= 0x846ca68bu; x ^= x >> 16u;
	return x;
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 i = INSTANCE_CUSTOM.xy * 15.0;
	i = floor(i + 0.5);
	float gap = size / 16.0;                                   // 8, 16 or 32 m
	ivec2 cell = ivec2(round(MODEL_MATRIX[3].xz / 8.0 + i * gap / 8.0));
	ivec2 on_map = zero_eight + cell;
	on_map.x = (on_map.x % 37500 + 37500) % 37500;
	uint h = mixed(uint(on_map.x) * 73856093u ^ uint(on_map.y + 40000) * 19349663u);
	vec4 luck = vec4(float(h & 255u), float((h >> 8u) & 255u), float((h >> 16u) & 255u), float((h >> 24u) & 255u)) / 255.0;
	float rank = all(equal(on_map % 4, ivec2(0))) ? 0.0 : all(equal(on_map % 2, ivec2(0))) ? 1.0 : 2.0;
	vec2 p = vec2(cell) * 8.0 + (luck.xy - 0.5) * 7.0;
	float d = away(p);
	vec4 b;
	vec2 rise;
	float y = height_at(p, d / 40.0, b, rise);                 // as fine as the ground is there
	float end = mix(1400.0, ends(rank, luck.z), smooth_);
	much = mix(step(d, 1400.0), 1.0 - smoothstep(end * 0.86, end, d), smooth_);
	float near_ = mix(step(d, 110.0), 1.0 - smoothstep(85.0, 135.0, d), smooth_);      // 1: a whole tree, 0: its picture
	bool stands = luck.w * 1.05 < b.a && y > 3.5 && length(rise + steep(p, b, 12.0)) < 0.72 && y < b.b - 15.0;      // the same answer from every distance
	there = (stands && much > 0.0 && (model ? near_ > 0.0 : near_ < 1.0)) ? 1.0 : 0.0;
	luck_ = vec2(luck.z, near_);
	float tall = mix(8.0, 14.5, fract(luck.z * 7.3 + luck.x)) ;
	float pine = step(luck.y, colour(p).a);
	vec3 v;
	if (model) {
		float turn = luck.x * 6.28;
		bool mine = (UV2.x > 0.5) == (pine > 0.5);             // the mesh holds both kinds
		v = mine ? vec3(VERTEX.x * cos(turn) + VERTEX.z * sin(turn), VERTEX.y, -VERTEX.x * sin(turn) + VERTEX.z * cos(turn)) * tall : vec3(0.0);
		NORMAL = vec3(NORMAL.x * cos(turn) + NORMAL.z * sin(turn), NORMAL.y, -NORMAL.x * sin(turn) + NORMAL.z * cos(turn));
		stuff = COLOR.rgb;
	} else {
		vec2 to = normalize(MAIN_CAM_INV_VIEW_MATRIX[3].xz - p + 0.001);
		side_ = vec3(to.y, 0.0, -to.x);
		v = (side_ * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * tall;
		UV = vec2((UV.x + floor(luck.x * 3.99)) / 4.0, (UV.y + pine) / 2.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
	v *= there;
	flat_at = vec3(p.x + v.x, y - 0.2 + v.y, p.y + v.z);
	vec3 w = flat_at;
	w.y -= drop(w.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz);
	if (there < 0.5) {
		w = vec3(0.0, -1e5, 0.0);
	}
	VERTEX = (w - MODEL_MATRIX[3].xyz) / vec3(size, 1.0, size);
	// the normal is only turned and the squares are as wide as they are long, so it may stay in the world's axes
	NORMAL = NORMAL * vec3(size, 1.0, size);
}

void fragment() {
	vec2 at = FRAGCOORD.xy + floor(luck_.x * 16.0) * vec2(1.0, 3.0);
	if (!dotted(at, much, true) || (model ? !dotted(at, luck_.y, true) : !dotted(at, luck_.y, false))) {
		discard;
	}
	vec3 col = stuff;
	vec3 n;
	if (model) {
		n = normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz);
	} else {
		vec4 c = texture(sheet, UV);
		if (c.a < 0.5) {
			discard;
		}
		col = c.rgb / max(c.a, 0.01);
		vec3 m = texture(sheet_normal, UV).rgb * 2.0 - 1.0;
		n = normalize(side_ * m.x + vec3(0.0, m.y, 0.0) + cross(side_, vec3(0.0, 1.0, 0.0)) * m.z);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	col *= 0.8 + 0.4 * luck_.x;
	ALBEDO = as_written(clamp(col, 0.0, 1.0));
	ROUGHNESS = 1.0;
	vec3 way = normalize(flat_at - CAMERA_POSITION_WORLD);
	FOG = vec4(as_written(sky_colour(vec3(way.x, 0.0, way.z))), hazy(CAMERA_POSITION_WORLD, flat_at));
}
