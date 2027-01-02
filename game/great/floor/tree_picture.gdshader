shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
#include "tree.gdshaderinc"
// Far trees: two triangles that face the eye. Each kind was painted from four sides, and from 0, 25 and 50 degrees up (tests/stage.gd, bake).
// INSTANCE_CUSTOM: x, y luck, z the kind / 255, w which way round it stands, 0 to 1, and 1 more for a tree that stands under other crowns. The instance's own size is the
// tree's size; its own turn is not used. COLOR.r: after how many kilometres it is no longer drawn. The same paint draws those near by and, in great/wood/far.gd, all the way to the horizon.
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D sheet_way : filter_nearest_mipmap, repeat_disable;
uniform vec2 forms[24];                                         // how many metres each kind's picture is wide, how high its middle lies
uniform vec2 cells = vec2(16.0, 18.0);
uniform vec2 span = vec2(0.0, 1e6);                             // metres: only trees from here to there are this crowd's, the next ones belong to another
uniform float lit = 0.62;                                      // leaves throw shade on each other. Whole trees show it, a picture only has this share of the sun
varying vec2 uv_;
varying flat vec2 first_;
varying flat float share_;
varying flat vec3 side_;
varying flat vec3 up_;
varying vec3 at;
varying flat float foot_;
varying float leafy;
varying float sunny;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	int kind = int(INSTANCE_CUSTOM.z * 255.0 + 0.5);
	level_ = level_of(foot, INSTANCE_CUSTOM, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float d = distance(foot.xz, eye.xz);
	float last = INSTANCE_CUSTOM.w < 1.0 ? COLOR.r * 1000.0 : 130.0 + 60.0 * INSTANCE_CUSTOM.x;
	level_.y *= 1.0 - smoothstep(last * 0.86, last, d);
	foot_ = foot.y;
	vec3 mid = foot + vec3(0.0, forms[kind].y * size, 0.0);
	vec3 way = normalize(eye + vec3(0.0, drop(foot.xz - eye.xz), 0.0) - mid);
	side_ = normalize(vec3(way.z, 0.0, -way.x) + vec3(1e-5, 0.0, 0.0));
	float rise = asin(clamp(way.y, 0.0, 1.0)) / 0.4363;
	up_ = rise > 0.02 ? cross(way, side_) : vec3(0.0, 1.0, 0.0);
	float steps = clamp(rise, 0.0, 1.999);
	share_ = fract(steps);
	float seen_from = fract(atan(way.x, way.z) / TAU - INSTANCE_CUSTOM.w + 1.125);      // which of the four sides looks here
	float number = float(kind) * 4.0 + floor(seen_from * 4.0);
	first_ = vec2(mod(number, cells.x), floor(number / cells.x) * 3.0 + floor(steps));
	uv_ = UV;
	at = mid + (side_ * (UV.x - 0.5) + up_ * (0.5 - UV.y)) * forms[kind].x * size * (1.0 + 0.5 * smoothstep(500.0, 2600.0, d));      // where there are fewer of them each fills a little more
	vec3 w = at;
	w.y -= drop(at.xz - eye.xz);
	VERTEX = d < span.x || d >= span.y || level_.y <= 0.0 ? vec3(0.0) : w;
	NORMAL = vec3(0.0, 1.0, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;                             // VERTEX is a place of the world already
}

void fragment() {
	if (elsewhere(FRAGCOORD.xy, level_)) {
		discard;
	}
	vec2 cell = first_ + vec2(0.0, dotted(FRAGCOORD.xy + level_.zw + 17.0, smoothstep(0.2, 0.8, share_), true) ? 1.0 : 0.0);
	vec2 uv = (clamp(uv_, 0.004, 0.996) + cell) / cells;
	vec2 gx = dFdx(uv_) / cells;
	vec2 gy = dFdy(uv_) / cells;
	vec4 c = textureGrad(sheet, uv, gx, gy);
	if (c.a < 0.45) {
		discard;
	}
	vec3 m = textureGrad(sheet_way, uv, gx, gy).rgb;
	bool leaf = m.b > 0.5;
	float sees = leaf ? (m.b - 0.52) / 0.48 : m.b / 0.48;
	vec2 q = m.xy * 2.0 - 1.0;
	vec3 n = normalize(side_ * q.x + up_ * q.y + cross(side_, up_) * sqrt(max(1.0 - dot(q, q), 0.0)));
	vec3 col = c.rgb;
	if (leaf) {
		float tree = fract(level_.z * 0.137);
		float own = noise_dot(uv_ * 90.0 + level_.zw);
		if (wood_year.y > 0.005 && fallen(tree, own)) {
			discard;
		}
		col *= vec3(1.10, 1.0, 1.02);
		col = autumn(mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.72), tree, own);
	}
	col = by_dark(col);
	ALBEDO = col;
	leafy = float(leaf);
	sunny = clouded(at) * mix(0.40, 1.0, smoothstep(6.0, 24.0, at.y - foot_));      // down between the trunks little of it arrives
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = col * from_sky(n, 0.35 + 0.65 * sees) + leafy * col * vec3(0.84, 0.86, 0.56) * (wood_up * 0.45 + wood_sun * 0.10 * sunny) * sees;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	float way = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += mix(max(way, 0.0), clamp(way * 0.5 + 0.2, 0.0, 1.0), leafy) * lit * sunny * wood_sun * 0.5;
}
