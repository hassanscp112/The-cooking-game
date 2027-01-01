// Butterflies over the kitchen garden: each is two small wings, the shader alone lets them fly from bed to bed. INSTANCE_CUSTOM: middle of its round (x, z), how high, its own number.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;

#include "../../look/evening.gdshaderinc"
varying vec3 at;
varying vec3 wears;

vec3 way(float t, vec4 own) {
	float n = own.w * 7.31;
	return vec3(own.x + 1.5 * sin(t * 0.31 + n) + 0.5 * sin(t * 0.83 + n * 2.0), own.z + 0.28 * sin(t * 1.9 + n) + 0.16 * sin(t * 4.3 + n), own.y + 1.1 * cos(t * 0.27 + n * 1.7) + 0.4 * sin(t * 1.07 + n));
}

void vertex() {
	float t = TIME + INSTANCE_CUSTOM.w * 40.0;
	vec3 p = way(t, INSTANCE_CUSTOM);
	vec3 to = normalize(way(t + 0.15, INSTANCE_CUSTOM) - p);
	vec3 side = normalize(cross(to, vec3(0.0, 1.0, 0.0)));
	float beat = 0.35 + 0.95 * sin(t * 15.0 + 3.0 * sin(t * 0.9));       // now and then it only glides
	vec3 wing = side * VERTEX.x * cos(beat) + vec3(0.0, abs(VERTEX.x) * sin(beat), 0.0) + to * VERTEX.z;
	VERTEX = p + wing;
	NORMAL = vec3(0.0, 1.0, 0.0);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wears = COLOR.rgb;
}

void fragment() {
	vec3 left = past_people(at);
	ALBEDO = vec3(0.0);
	EMISSION = wears * (left.x * from_sky(vec3(0.0, 1.0, 0.0)) + left.y * from_sun(at, vec3(0.0, 1.0, 0.0)));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
