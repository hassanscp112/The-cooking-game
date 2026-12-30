// Leaves of the green valley. As lands/plant.gdshader, and: bunches of leaves turn to the eye (`turns` 1), so that none is ever seen from its edge.
// Corner colour: how open it lies (r), how much it sways (g), how big the bunch is (b, of 4 m).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
stencil_mode write, 7;                                        // no ink lines round every leaf (green.gd)

#include "../light.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform vec3 other = vec3(1.0);                              // some of a crowd are more like this
uniform float sway = 0.06;
uniform float lives = 1.0;                                    // how much light comes through a leaf
uniform float turns = 1.0;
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
	float luck = fract(NORMAL.x * 57.3 + NORMAL.y * 13.7 + NORMAL.z * 91.1);
	if (turns > 0.5) {
		vec3 to = normalize((CAMERA_POSITION_WORLD - land_at) - at);
		vec3 right = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001));
		vec3 high = cross(to, right);
		vec2 q = step(0.5, fract(UV * 4.0)) * 2.0 - 1.0;      // which corner
		float a = luck * 6.2831853;
		q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
		float s = COLOR.b * 4.0 * 0.5 * length(MODEL_MATRIX[1].xyz);
		at += (right * q.x + high * q.y) * s + to * s * 0.35 * (luck - 0.5);
	}
	up = max(at.y - foot.y, 0.0);
	float gust = 0.5 + 0.5 * sin(TIME * 0.7 - dot(foot.xz, vec2(0.050, 0.031)));      // the wind comes in waves over the land
	float t = TIME * 1.7 + foot.x * 0.9 + foot.z * 1.3;
	at.xz += (vec2(sin(t + at.y), 0.7 * cos(t * 0.8 + at.x)) * 0.5 + vec2(0.9, 0.45) * gust) * sway * COLOR.g;
	at.y -= up * smoothstep(gone * 0.75, gone, distance(foot, (CAMERA_POSITION_WORLD - land_at))) * 1.05;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = mix(tint, other, clamp(INSTANCE_CUSTOM.x * 0.75 + luck * 0.35, 0.0, 1.0)) * (0.80 + 0.30 * INSTANCE_CUSTOM.y + 0.16 * luck);
}

void fragment() {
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
}
