// Rain far out over the sea: grey veils that hang under the clouds and lean with the wind. Three cards at the edge of the world, moved about by lands/cliffs/cliffs.gd.
shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://lands/light.gdshaderinc"
uniform vec3 under = vec3(0.5);
uniform float there = 1.0;
uniform vec4 showers[3];                                      // which way (x, z), half as wide (as a slope), how strong
varying flat vec4 mine;
varying vec2 on;

void vertex() {
	int i = int(UV2.x + 0.5);
	mine = showers[i];
	on = VERTEX.xy;                                           // -1 to 1 across, 0 to 1 up
	vec3 d = vec3(mine.x, 0.0, mine.y);
	vec3 side = vec3(-mine.y, 0.0, mine.x);
	vec3 at = (CAMERA_POSITION_WORLD - land_at) + 5000.0 * (d + side * (VERTEX.x * mine.z - VERTEX.y * 0.05) + vec3(0.0, VERTEX.y * 0.19 - 0.004, 0.0));
	VERTEX = (VIEW_MATRIX * vec4(at + land_at, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 1e-6;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION.z = -POSITION.w * 0.99998;
#endif
}

void fragment() {
	float luck = mine.x * 3.1;
	float wide = textureLod(drifting, vec2(on.x * mine.z * 0.9 + luck, on.y * 0.05 + TIME * 0.004), 0.0).r;
	float fine = textureLod(drifting, vec2(on.x * mine.z * 5.3 + luck, on.y * 0.09 + TIME * 0.010), 0.0).r;
	float a = clamp(1.35 - 1.5 * abs(on.x) + (wide - 0.5) * 1.8, 0.0, 1.0) * clamp(0.62 + (fine - 0.5) * 1.5 + (wide - 0.5), 0.0, 1.0);
	a *= smoothstep(1.0, 0.40, on.y) * mine.w * there * 0.85;
	a = floor(a * 10.0 + 0.5) / 10.0;
	if (a < 0.02) {
		discard;
	}
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 way = normalize(mat3(INV_VIEW_MATRIX) * v.xyz);
	vec3 low = air + air_glow * pow(max(dot(way, sun_to), 0.0), 4.0);
	ALBEDO = mix(low, under * 0.80, 0.55);
	ALPHA = a;
}
