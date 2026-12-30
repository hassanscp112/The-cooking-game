// Leaves, grass, ferns and ivy that grow where daylight falls into the caves. The same as lands/plant.gdshader, but with the light of the caves, and hardly any wind.
// Corner colour: how open it lies (r), how much it sways (g), how far up it grows (b).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../light.gdshaderinc"
#include "cave_light.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform vec3 other = vec3(1.0);
uniform float sway = 0.03;
uniform float gone = 1e6;
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying vec3 got;
varying flat vec3 mine;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float t = TIME * 1.1 + foot.x * 0.9 + foot.z * 1.3;
	at.xz += vec2(sin(t + at.y * 0.6), 0.7 * cos(t * 0.8 + at.x)) * sway * COLOR.g;
	at.y -= max(at.y - foot.y, 0.0) * smoothstep(gone * 0.75, gone, distance(foot, (CAMERA_POSITION_WORLD - land_at))) * 1.05;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	got = air_light(at + vec3(0.0, 0.6, 0.0));
	mine = mix(tint, other, INSTANCE_CUSTOM.x) * (0.80 + 0.40 * INSTANCE_CUSTOM.y);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level && at.y < level) {
		discard;
	}
	vec4 c = texture(sheet, UV);
	if (c.a < 0.42) {
		discard;
	}
	vec3 look = normalize(at - eye);
	vec3 col = mix(c.rgb, vec3(0.42), plain) * mine;
	float through = pow(max(dot(look, sun_to), 0.0), 2.0);
	float open = mix(0.45, 1.0, COLOR.r);
	vec3 sunny = sun_light * mix(vec3(clamp(dot(way, sun_to) * 0.4 + 0.6, 0.0, 1.0)), vec3(1.25, 1.15, 0.55), through * 0.8) * sun_in(at) * mix(0.45, 1.0, COLOR.r);
	col *= (lit(got, way) + worm_light(at)) * open * 1.25 + sunny + from_fire(at, vec3(0.0, 1.0, 0.0));
	ALBEDO = cave_air(calm(col), at, eye, got.x);
}
