#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform vec3 other = vec3(1.0);                              // some of a crowd are more like this
uniform float sway = 0.06;
uniform float lives = 1.0;                                    // how much light comes through a leaf
uniform float silver = 0.0;                                   // how much of its underside a leaf shows in the wind
uniform float wave = 0.0;                                     // how much lighter ripe stalks are where the wind bends them
uniform float keeps = 0.0;                                    // how much it keeps its own colour in the red light of evening (lavender stays violet)
uniform float gone = 1e6;                                     // from here on it is not drawn: it sinks into the ground before
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying float blow;
varying flat vec3 mine;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = max(at.y - foot.y, 0.0);
	float gust = 0.5 + 0.5 * sin(TIME * 0.7 - dot(at.xz, vec2(0.050, 0.031)));      // the wind comes in waves over the land, the same as in fields.gdshader
	float t = TIME * 1.7 + at.x * 0.9 + at.z * 1.3;
	at.xz += (vec2(sin(t + at.y), 0.7 * cos(t * 0.8 + at.x)) * 0.5 + vec2(0.9, 0.45) * gust) * sway * COLOR.g;
	at.y -= up * smoothstep(gone * 0.72, gone, distance(foot, (CAMERA_POSITION_WORLD - land_at))) * 1.05;
	blow = smoothstep(0.35, 1.0, gust);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = mix(tint, other, INSTANCE_CUSTOM.x) * (0.84 + 0.32 * INSTANCE_CUSTOM.y);
}

vec3 leaf(vec2 uv, vec4 corner, vec3 eye) {
	if (eye.y < level && at.y < level) {
		discard;
	}
	vec4 c = texture(sheet, uv);
	if (c.a < 0.42) {
		discard;
	}
	vec3 look = normalize(at - eye);
	vec3 col = c.rgb;
	if (silver > 0.0) {
		float leaf_ = rnd(floor(uv * 170.0) + floor(at.xz * 1.7));
		float turned = step(1.0 - silver * (0.10 + 0.55 * blow * (0.6 + 0.4 * sin(TIME * 2.3 + leaf_ * 40.0))), leaf_);
		col = mix(col, vec3(0.50, 0.56, 0.50), turned * 0.6);
	}
	col = mix(col, vec3(0.42), plain) * mine * (1.0 + wave * (blow - 0.35) * corner.b);
	float free = sun_free(at, up + 0.35);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0) * lives;
	float open = corner.r;
	vec3 sunny = sun_light * mix(vec3(clamp(dot(way, sun_to) * 0.55 + 0.45, 0.0, 1.0)), vec3(1.30, 1.12, 0.60), through * 0.8) * free * mix(0.25, 1.0, open);
	vec3 light = from_sky(way) * open + sunny;
	light = mix(light, vec3(dot(light, vec3(0.3, 0.55, 0.15))), keeps);
	col *= light + from_fire(at, vec3(0.0, 1.0, 0.0));
	return through_air(col, at, eye);
}
