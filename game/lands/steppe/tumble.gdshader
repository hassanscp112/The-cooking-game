// Dry bushes that the wind rolls over the plain: a round tangle of twigs on a card that faces the eye and turns with the way it rolls.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#include "res://lands/light.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform float plain = 0.0;
varying vec3 at;
varying float up;

void vertex() {
	vec3 mid = (MODEL_MATRIX[3].xyz - land_at);
	float r = length(MODEL_MATRIX[0].xyz);
	vec3 to = normalize((CAMERA_POSITION_WORLD - land_at) - mid);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	vec3 over = cross(to, right);
	float a = INSTANCE_CUSTOM.x * TAU * (dot(right, INSTANCE_CUSTOM.yzw * 2.0 - 1.0) > 0.0 ? -1.0 : 1.0);      // it rolls the way it goes, from whichever side one looks
	vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	at = mid + (right * p.x + over * p.y) * r;
	up = p.y;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.45) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	float free = sun_free(at, 0.5);
	vec3 lit = from_sky(vec3(0.0, up, 0.0)) * (0.70 + 0.25 * up) + sun_light * free * (0.42 + 0.30 * up + 0.5 * pow(max(dot(look, sun_to), 0.0), 3.0)) + from_fire(at, normalize(fire_at - at));
	ALBEDO = through_air(mix(c.rgb, vec3(0.42), plain) * tint * lit, at, eye);
	ALPHA = 1.0;
}
