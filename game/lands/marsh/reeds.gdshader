// Reeds and bulrushes: cards higher than two men. Gusts run over the beds, light comes through them from behind, and down between the stems it is dark.
// Corner colour: how open it lies (r), how much it sways (g), how far up the plant it is (b).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/marsh/wind.gdshaderinc"
#include "res://lands/marsh/lamps.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform vec3 other = vec3(1.0);
uniform vec3 low_tint = vec3(0.50, 0.44, 0.34);              // the feet of the stems, in the shade of all the others
uniform float dark_to = 2.4;                                  // up to how many metres they are dark
uniform float sway = 0.55;
uniform float lives = 1.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying flat vec3 mine;
varying vec3 warm;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = max(at.y - max(foot.y, level), 0.0);
	float g = gust(foot.xz);
	float t = TIME * 1.5 + foot.x * 0.9 + foot.z * 1.3;
	vec2 bend = wind_way * (g * 0.85 + 0.10) + vec2(sin(t), 0.7 * cos(t * 0.8)) * (0.05 + 0.10 * g);
	at.xz += bend * sway * COLOR.g;
	at.y -= dot(bend, bend) * sway * 0.22 * COLOR.g;
	warm = from_lamps(at, vec3(0.0));
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = mix(tint, other, INSTANCE_CUSTOM.x) * (0.82 + 0.34 * INSTANCE_CUSTOM.y) * (1.0 + 0.10 * g * COLOR.b);
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec4 c = texture(sheet, UV);
	if (c.a < 0.42) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	float high = smoothstep(0.0, dark_to, up);
	vec3 col = c.rgb * mine * mix(low_tint, vec3(1.0), high);
	float free = sun_free(at, up + 0.55);
	float through = pow(max(dot(look, sun_to), 0.0), 3.0) * lives;
	float open = mix(0.42, 1.0, high);
	vec3 sunny = sun_light * mix(vec3(clamp(dot(way, sun_to) * 0.45 + 0.50, 0.0, 1.0)), vec3(1.30, 1.14, 0.80), through * 0.85) * free * mix(0.35, 1.0, high);
	col *= from_sky(way) * open + sunny + from_fire(at, vec3(0.0, 1.0, 0.0)) + warm * 2.0;
	ALBEDO = through_air(col, at, eye);
}
