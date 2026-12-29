// Lime that hangs like cloth: striped along the line the water ran, thin enough that light comes through. UV in metres: along it, and down from the roof.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "cave_light.gdshaderinc"
uniform float level = -1e6;
uniform float which[1];
uniform vec3 tint[1];
uniform vec2 usual = vec2(0.42, 0.10);
varying vec3 at;
varying vec3 way;
varying vec3 got;
varying vec3 behind;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	got = vec3(COLOR.rg, dot(CUSTOM0, hours_a) + dot(CUSTOM1, hours_b));
	behind = air_light(at - way * 0.8 - vec3(0.0, 0.5, 0.0));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	if (eye.y < level && at.y < level) {
		discard;
	}
	float far = distance(at, eye);
	vec3 col = stuff(which[0], side_of(at, way), far, 0.7) * tint[0];
	float y = UV.y + 0.05 * sin(UV.x * 2.3 + floor(UV.x / 3.0));
	float band = textureLod(drifting, vec2(y * 0.21 , 0.37), 0.0).r * 0.6 + textureLod(drifting, vec2(y * 0.74 , 0.71), 0.0).r * 0.4;
	band = floor(clamp((band - 0.32) * 2.7, 0.0, 1.0) * 4.0 + 0.5) / 4.0;
	col *= mix(vec3(0.86, 0.68, 0.50), vec3(1.12, 1.06, 0.96), band);
	vec3 light = lit(got, way) * 0.80 + lit(behind, -way) * vec3(0.62, 0.46, 0.30) * COLOR.b + sun_light * sun_in(at) * 0.55 + from_fire(at, way);
	ALBEDO = cave_air(col * light, at, eye, got.x);
}
