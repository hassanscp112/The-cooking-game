// The edge of the reeds from further away: long pieces of it that always face the eye, three different ones, some of them the other way round.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/marsh/wind.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec4 boxes[3];                                        // left, top, wide, high in the picture
uniform float wide = 1.75;                                    // how wide beside how high
uniform vec3 tint = vec3(1.0);
uniform vec3 other = vec3(1.0);
uniform vec3 low_tint = vec3(0.50, 0.44, 0.34);
uniform float lives = 1.0;
varying vec3 at;
varying float up;
varying flat vec3 mine;
varying float high;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - foot;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x));
	float s = length(MODEL_MATRIX[1].xyz);
	high = VERTEX.y;
	at = foot + right * VERTEX.x * s * wide + vec3(0.0, VERTEX.y * s, 0.0);
	float g = gust(foot.xz);
	at.xz += wind_way * g * 0.35 * VERTEX.y;
	up = max(at.y - max(foot.y, level), 0.0);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	int i = int(INSTANCE_CUSTOM.x * 2.999);
	vec2 q = UV;
	if (fract(INSTANCE_CUSTOM.x * 37.0) > 0.5) {
		q.x = 1.0 - q.x;
	}
	UV = boxes[i].xy + q * boxes[i].zw;
	mine = mix(tint, other, fract(INSTANCE_CUSTOM.y * 7.0)) * (0.84 + 0.30 * INSTANCE_CUSTOM.y) * (1.0 + 0.10 * g);
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec4 c = texture(sheet, UV);
	if (c.a < 0.45) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	vec3 way = normalize(vec3(-look.x, 0.5, -look.z));
	float h = smoothstep(0.0, 0.50, high);
	vec3 col = c.rgb * mine * mix(low_tint, vec3(1.0), h);
	float free = sun_free(at, up + 0.7);
	float through = pow(max(dot(look, sun_to), 0.0), 3.0) * lives;
	vec3 sunny = sun_light * mix(vec3(clamp(dot(way, sun_to) * 0.45 + 0.50, 0.0, 1.0)), vec3(1.30, 1.14, 0.80), through * 0.85) * free * mix(0.35, 1.0, h);
	col *= from_sky(way) * mix(0.42, 1.0, h) + sunny;
	ALBEDO = through_air(col, at, eye);
}
