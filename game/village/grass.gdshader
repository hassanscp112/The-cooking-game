// Tall grass: solid blades, two or three dots wide. It writes no depth, so the ink finds nothing to go round: with lines round every blade it would be a black bush.
// The corner colour says how dark a spot is (r) and how much it sways (g).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://look/evening.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
varying vec3 at;
varying flat float wears;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.xz += vec2(sin(TIME * 1.1 + at.x * 0.7 + at.z * 0.4), 0.6 * sin(TIME * 0.8 + at.x * 0.3 - at.z * 0.9)) * 0.045 * COLOR.g;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	wears = mod(floor(UV2.x + 0.5), 32.0);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 col = textureLod(tiles, vec3(UV, wears), 2.0).rgb * (abs(wears - 7.0) < 0.5 ? vec3(1.30, 1.50, 0.82) : vec3(1.25));      // green blades are fresher than the meadow they stand in
	ALBEDO = col * COLOR.r;
	vec3 left = past_people(at);
	float through = pow(max(dot(normalize(at - CAMERA_POSITION_WORLD), sun_to), 0.0), 2.0);      // against the light it glows in its own colour
	vec3 sunny = sun_light * mix(vec3(0.62), vec3(1.25, 1.15, 0.55), through) * (mix(0.35, 1.0, COLOR.r) * sun_sees(at)) * left.y;
	EMISSION = col * (COLOR.r * left.x * from_sky(vec3(0.0, 1.0, 0.0)) + sunny);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
	ALPHA = 1.0;
}
