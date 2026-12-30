// The hill of hay over the one who sleeps in the barn, and two boots. `breath`: how high the hill is, 0 to 1. `toes`: how much they curl. Also the stalks that fly up when somebody lands in the hay.
// The shape comes from tools/art/village/hay_life.py: COLOR.r light, g the part in eighths (0 the hill, 1 and 2 the boots), b how much a corner moves. UV2: the tile, the dye.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float lamp_power = 0.0;
uniform vec3 lantern = vec3(0.0);
uniform float breath = 0.0;
uniform float toes = 0.0;
const vec3 DYES[16] = {vec3(1.0), vec3(0.66, 0.20, 0.13), vec3(0.80, 0.52, 0.20), vec3(0.24, 0.34, 0.50), vec3(0.42, 0.52, 0.34), vec3(0.84, 0.37, 0.12), vec3(1.0, 0.93, 0.76),
	vec3(0.62, 0.40, 0.56), vec3(0.62, 0.95, 0.42), vec3(0.95, 1.55, 0.98), vec3(0.86, 0.56, 0.26), vec3(0.50, 0.46, 0.44), vec3(0.22, 0.21, 0.21), vec3(0.42, 0.32, 0.22), vec3(1.22, 1.18, 1.06), vec3(1.0)};      // as in village.gdshader
varying vec3 at;
varying flat vec2 wears;

void vertex() {
	float part = floor(COLOR.g * 8.0);
	if (part == 0.0) {
		VERTEX.y += COLOR.b * COLOR.b * 0.075 * breath;
		VERTEX.xz *= 1.0 + 0.03 * COLOR.b * breath;
	} else {
		float side = part * 2.0 - 3.0;
		VERTEX.z -= COLOR.b * COLOR.b * 0.075 * toes;
		VERTEX.x += side * COLOR.b * (0.010 * breath + 0.055 * toes);
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wears = floor(UV2 + 0.5);
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 col = texture(tiles, vec3(UV, wears.x)).rgb * DYES[int(wears.y)];
	float light = COLOR.r * 0.80;                                // it lies under the roof
	vec3 left = past_people(at);
	vec3 to = lantern - at;
	float warm = lamp_power * (0.35 + 0.65 * max(dot(face, normalize(to)), 0.0)) / (1.0 + dot(to, to) / 5.0);
	EMISSION = col * (light * left.x * from_sky(face) + mix(0.35, 1.0, light) * left.y * from_sun(at, face) + vec3(1.0, 0.60, 0.28) * 2.6 * light * warm);
	ALBEDO = col * light;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
