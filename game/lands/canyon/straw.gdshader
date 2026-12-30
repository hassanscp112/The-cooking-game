// Thin dry grass of the canyon: lands/plant.gdshader, but it leaves no mark in the depth picture, so it gets no ink.
// With ink lines round them small tufts of straw look like little animals from afar. ALPHA puts it behind everything solid in the order of drawing.
// Corner colour: how open it lies (r), how much it sways (g), how far up the plant it grows (b).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform vec3 other = vec3(1.0);                              // some of a crowd are more like this
uniform float sway = 0.06;
uniform float lives = 1.0;                                    // how much light comes through a leaf
uniform float gone = 1e6;                                     // from here on it is not drawn: it sinks into the ground before
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying flat vec3 mine;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = max(at.y - foot.y, 0.0);
	float gust = 0.5 + 0.5 * sin(TIME * 0.7 - dot(foot.xz, vec2(0.050, 0.031)));      // the wind comes in waves over the land
	float t = TIME * 1.7 + foot.x * 0.9 + foot.z * 1.3;
	at.xz += (vec2(sin(t + at.y), 0.7 * cos(t * 0.8 + at.x)) * 0.5 + vec2(0.9, 0.45) * gust) * sway * COLOR.g;
	at.y -= up * smoothstep(gone * 0.75, gone, distance(foot, (CAMERA_POSITION_WORLD - land_at))) * 1.05;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = mix(tint, other, INSTANCE_CUSTOM.x) * (0.80 + 0.40 * INSTANCE_CUSTOM.y);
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
	vec3 col = mix(c.rgb, vec3(0.42), plain) * mine;
	float free = sun_free(at, up + 0.35);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0) * lives;
	float open = COLOR.r;
	vec3 sunny = sun_light * mix(vec3(clamp(dot(way, sun_to) * 0.55 + 0.45, 0.0, 1.0)), vec3(1.25, 1.15, 0.55), through * 0.8) * free * mix(0.25, 1.0, open);
	col *= from_sky(way) * open + sunny + from_fire(at, vec3(0.0, 1.0, 0.0));
	ALBEDO = through_air(col, at, eye);
	vec3 cut = normalize(cross(dFdx(at), dFdy(at)));          // seen along its face a picture is only a line, and from above a tuft's lines would draw a sign on the ground
	ALPHA = 1.0 - smoothstep(gone * 0.55, gone * 0.95, distance(at, eye)) * 0.9 * smoothstep(0.10, 0.34, abs(dot(cut, look)));
}
