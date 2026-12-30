// Sand that the wind blows over the edge of the great dune: a low curtain that stands on the edge, full of holes that fly past. UV.x: metres along the edge, UV.y: 0 at the edge, 1 at the top.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float flies = 1.0;
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float gust = textureLod(drifting, vec2(UV.x * 0.006 - TIME * 0.02, 0.4), 0.0).r;
	float a = textureLod(drifting, vec2(UV.x * 0.035 + UV.y * 0.05, UV.y * 0.16 - TIME * 0.22), 0.0).r + 0.5 * textureLod(drifting, vec2(UV.x * 0.11, UV.y * 0.4 - TIME * 0.6), 0.0).r;
	float there = smoothstep(0.62, 1.15, a) * smoothstep(0.40, 0.66, gust) * pow(1.0 - UV.y, 1.6) * COLOR.r * flies * smoothstep(7.0, 22.0, distance(at, (CAMERA_POSITION_WORLD - land_at)));      // close by it would show that it is a sheet
	there = floor(there * 6.0 + rnd(FRAGCOORD.xy)) / 6.0;
	if (there < 0.05) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	vec3 col = vec3(0.62, 0.48, 0.40) * (sky_up + sun_light * (0.55 + 0.9 * pow(max(dot(look, sun_to), 0.0), 3.0)) * sun_free(at, 3.0));
	ALBEDO = through_air(mix(col, vec3(0.42), plain), at, eye);
	ALPHA = min(there, 0.8);
}
