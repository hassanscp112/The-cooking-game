// Great heaped clouds on the edge of the sea (tools/art/lands/towers.py). They stand so far away that they only turn with the eye and drift along the edge of the world; the hour paints them in few clear tones.
shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://lands/light.gdshaderinc"
uniform sampler2D heaps : filter_nearest, repeat_disable, hint_default_transparent;
uniform vec3 cloud = vec3(0.8);
uniform vec3 under = vec3(0.5);
uniform vec3 disc = vec3(0.0);
uniform float there = 1.0;
uniform float gone = 0.0;                                     // how far they have drifted (radians)
const float MANY = 4.0;
varying flat vec2 who;
varying flat vec3 to_it;

void vertex() {                                               // INSTANCE_CUSTOM: which, which way round, how wide (radians / 2), how low its foot; COLOR.r: where (turns)
	float a = COLOR.r * 6.28319 + gone;
	to_it = vec3(cos(a), 0.0, sin(a));
	vec3 right = vec3(-to_it.z, 0.0, to_it.x);
	float w = tan(INSTANCE_CUSTOM.z * 0.9 + 0.05);
	vec3 at = to_it + right * VERTEX.x * w + vec3(0.0, (VERTEX.y + 1.0) * w * 0.75 - INSTANCE_CUSTOM.w * 0.05, 0.0);
	who = vec2(floor(INSTANCE_CUSTOM.x * 3.99), INSTANCE_CUSTOM.y > 0.5 ? -1.0 : 1.0);
	VERTEX = mat3(VIEW_MATRIX) * at * 9000.0;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 1e-6;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION.z = -POSITION.w * 0.99998;
#endif
}

void fragment() {
	vec2 q = UV;
	if (who.y < 0.0) {
		q.x = 1.0 - q.x;
	}
	vec4 c = textureLod(heaps, vec2((who.x + clamp(q.x, 0.003, 0.997)) / MANY, clamp(q.y, 0.003, 0.997)), 0.0);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 way = normalize(mat3(INV_VIEW_MATRIX) * v.xyz);
	if (c.a < 0.5 || way.y < -0.004 || there < 0.01) {
		discard;
	}
	vec2 f = (c.rg * 2.0 - 1.0) * vec2(who.y, 1.0);
	vec3 right = vec3(-to_it.z, 0.0, to_it.x);
	vec3 face = normalize(right * f.x + vec3(0.0, f.y, 0.0) - to_it * sqrt(max(1.0 - dot(f, f), 0.02)));
	float to_sun = max(dot(way, sun_to), 0.0);
	float lit = clamp(dot(face, sun_to) * 0.66 + 0.34 + 0.12 * face.y, 0.0, 1.0) * (1.0 - 0.55 * c.b) + 0.06;
	lit = floor(lit * 5.0 + 0.5) / 5.0;
	vec3 low = air + air_glow * pow(to_sun, 4.0);
	vec3 shade = mix(under, low, 0.30);                       // what lies in shade so far away has the colour of the air
	vec3 puff = mix(shade, cloud * 1.04, lit);
	puff += (disc * 0.35 + air_glow) * pow(to_sun, 10.0) * (1.0 - c.b) * 0.5;
	float dust = exp(-max(way.y, 0.0) * 13.0) * 0.80 + 0.10;
	dust = floor(dust * 12.0 + 0.5) / 12.0;
	ALBEDO = mix(puff, low, dust);
	ALPHA = floor(there * 8.0 + 0.5) / 8.0;
}
