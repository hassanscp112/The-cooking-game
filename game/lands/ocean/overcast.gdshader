// A closed sky: one low layer of cloud from edge to edge, with darker rags of it flying under it. Drawn over the single clouds, as thick as the weather is bad.
shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://lands/light.gdshaderinc"
uniform vec3 cloud = vec3(0.6);
uniform vec3 under = vec3(0.4);
uniform float closed = 0.0;
uniform vec2 gone = vec2(0.0);                                // how far it has flown, km

void vertex() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION = vec4(VERTEX.xy, -0.99998, 1.0);
#else
	POSITION = vec4(VERTEX.xy, 0.000002, 1.0);
#endif
}

float lumps(vec2 p) {
	return textureLod(drifting, p, 0.0).r * 0.56 + textureLod(drifting, p * 2.7 + 0.31, 0.0).r * 0.27 + textureLod(drifting, p * 7.1 + 0.77, 0.0).r * 0.17;
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 way = normalize(mat3(INV_VIEW_MATRIX) * (v.xyz / v.w - EYE_OFFSET));
	if (closed < 0.01 || way.y < -0.01) {
		discard;
	}
	float up = max(way.y, 0.0);
	vec2 p = way.xz / (sqrt(up * up + 0.012) + 0.02);            // where the look meets a roof, that bends down to the edge of the world
	float a = lumps(p * 0.085 - gone * 0.10);
	float lit = lumps(p * 0.085 - gone * 0.10 + normalize(sun_to.xz + 1e-4) * 0.018);
	float rag = lumps(p * 0.19 + 0.4 - gone * 0.31);
	vec3 low = air + air_glow * pow(max(dot(way, sun_to), 0.0), 4.0);
	float shade = clamp(0.50 + (a - lit) * 4.2 - (a - 0.5) * 1.5, 0.0, 1.0);
	shade = floor(shade * 9.0 + 0.5) / 9.0;
	vec3 col = mix(under * 0.78, cloud * 0.92, shade);
	float dark = smoothstep(0.50, 0.68, rag) * 0.62;
	col = mix(col, under * 0.60, floor(dark * 6.0 + 0.5) / 6.0);
	col = mix(col, low, exp(-up * 11.0) * 0.85);
	ALBEDO = col;
	float there = smoothstep(1.02 - closed * 1.05, 1.22 - closed * 1.05, a * 0.8 + 0.22);
	ALPHA = clamp(floor(there * 6.0 + 0.5) / 6.0, 0.0, 1.0) * smoothstep(-0.01, 0.03, way.y);
}
