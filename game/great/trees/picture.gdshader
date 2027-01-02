shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, cull_disabled;
#include "air.gdshaderinc"
#include "haze.gdshaderinc"
#include "level.gdshaderinc"
// Far trees: two triangles that face the eye. Each kind was painted from four sides, and from 0, 25 and 50 degrees up (tests/stage.gd, bake).
// INSTANCE_CUSTOM: x, y luck, z the kind / 255, w which way round it stands, 0 to 1. The instance's own size is the tree's size; its own turn is not used.
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D sheet_way : filter_nearest_mipmap, repeat_disable;
uniform vec2 forms[24];                                         // how many metres each kind's picture is wide, how high its middle lies
uniform vec2 cells = vec2(16.0, 18.0);                         // 4 kinds beside each other, 6 under each other
uniform vec3 shine : source_color = vec3(0.58, 0.69, 0.28);
uniform vec3 turned : source_color = vec3(0.75, 0.42, 0.10);
uniform float turning = 0.0;
uniform float lit = 0.62;                                      // leaves throw shade on each other. Whole trees show it, a picture only has this share of the sun
varying vec2 uv_;
varying flat vec2 first_;
varying flat float share_;
varying flat vec3 side_;
varying flat vec3 up_;
varying vec3 at;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	int kind = int(INSTANCE_CUSTOM.z * 255.0 + 0.5);
	level_ = level_of(foot, INSTANCE_CUSTOM, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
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
	at = mid + (side_ * (UV.x - 0.5) + up_ * (0.5 - UV.y)) * forms[kind].x * size;
	vec3 w = at;
	w.y -= drop(at.xz - eye.xz);
	VERTEX = w;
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
		float t = smoothstep(0.0, 1.0, turning * 1.5 - 0.5 * fract(level_.z * 0.137));
		col = mix(col, turned * (0.35 + 2.0 * dot(c.rgb, vec3(0.3, 0.6, 0.1))), t);
	}
	ALBEDO = col;
	BACKLIGHT = leaf ? shine : vec3(0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = col * from_sky(n, sees) * (leaf ? 0.9 : 1.25) + (leaf ? (0.35 + 1.6 * c.g) * shine * (sky_up * 0.55 + sun_in * 0.16) * sees * 0.8 : vec3(0.0));
	ROUGHNESS = 1.0;
	FOG = hazy(at, CAMERA_POSITION_WORLD);
}

void light() {
	float way = dot(NORMAL, LIGHT);
	float leafy = step(0.01, BACKLIGHT.g);
	vec3 o = mix(vec3(max(way, 0.0)), vec3(clamp(way * 0.70 + 0.16, 0.0, 1.0)) + BACKLIGHT * max(-way, 0.0) * 1.3, leafy);
	DIFFUSE_LIGHT += o * lit * LIGHT_COLOR / PI;
}
