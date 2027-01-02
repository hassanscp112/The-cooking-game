shader_type spatial;
// The land: nine rings of squares round whoever rides, each twice as coarse as the one inside. Towards its edge a ring turns into the next one, so nothing ever jumps.
render_mode world_vertex_coords, ambient_light_disabled, specular_disabled, fog_disabled, cull_back;
#define LAND
#include "res://grey.gdshaderinc"
uniform float wide = 1.0;                        // of one square
uniform vec3 hole = vec3(0.0);                   // the finer ring inside: its middle on the land, and how far it reaches
varying vec2 map_at;
varying highp vec3 at;
varying float shade_far;
varying float thin;

void vertex() {
	vec2 p = round((VERTEX.xz + g_zero) / wide) * wide;
	vec2 e = abs(p - g_zero - g_eye.xz) / (wide * 96.0);
	float turns = clamp((max(e.x, e.y) - 0.70) / 0.21, 0.0, 1.0);
	p -= mod(p, 2.0 * wide) * turns;
	float d = distance(p - g_zero, g_eye.xz);
	float h = height_of(p);
	if (d > 230.0) {
		float l = level_of(p);
		if (l > h) h = mix(h, l, smoothstep(240.0, 340.0, d));
		vec4 r = roof_of(p, clamp(log2(wide / 4.0), 0.0, 6.0));
		h += risen(d) * r.r * 0.80 * smoothstep(0.25, 0.8, r.g);
	}
	map_at = p;
	VERTEX = vec3(p.x - g_zero.x, h - drop(p - g_zero - g_eye.xz), p.y - g_zero.y);
	at = VERTEX;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (hole.z > 0.0 && max(abs(map_at.x - hole.x), abs(map_at.y - hole.y)) < hole.z) discard;
	float d = length(at - g_eye);
	vec2 p = map_at;
	float k = on_land(p);
	float lod = max(0.0, log2(d / 500.0));
	vec2 s = vec2(0.0);
	if (k > 0.0) s = (textureLod(t_steep, p / WIDE, lod).ra * 255.0 - 127.5) / 255.0 * 4.0 * k;
	if (k < 1.0) {
		float g = max(6.0, d * 0.006);
		s += vec2(height_of(p + vec2(g, 0.0)) - height_of(p - vec2(g, 0.0)), height_of(p + vec2(0.0, g)) - height_of(p - vec2(0.0, g))) / (2.0 * g) * (1.0 - k);
	}
	vec4 r = roof_of(p, max(0.0, log2(d / 1200.0)));
	float up = risen(d) * smoothstep(0.25, 0.8, r.g);
	float a = textureLod(g_puffs, p / 41.0, max(0.0, log2(d / 60.0))).r, b = textureLod(g_puffs, p / 7.3, max(0.0, log2(d / 14.0))).g, c = textureLod(g_puffs, p / 2.1, max(0.0, log2(d / 5.0))).r;
	float tone = 0.35 + 0.16 * (a - 0.5) + 0.10 * (b - 0.5) + 0.20 * (c - 0.5) * (1.0 - smoothstep(10.0, 45.0, d));
	tone = mix(tone, 0.27 + 0.08 * (b - 0.5), smoothstep(0.55, 1.0, length(s)) * 0.6);
	tone = mix(tone, 0.58 + 0.12 * (c - 0.5) + 0.05 * (b - 0.5), smoothstep(0.18, 0.55, r.a) * (1.0 - up));
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	if (up > 0.0) {                                 // the roof of crowns
		vec2 w = vec2(textureLod(g_puffs, p / 160.0, lod).r, textureLod(g_puffs, p / 160.0, lod).g) - 0.5;
		n = normalize(mix(n, normalize(n + vec3(w.x, 0.0, w.y) * 1.3), up));
		tone = mix(tone, 0.30 + 0.16 * (textureLod(g_puffs, p / 90.0, lod).r - 0.5), up);
	}
	float lit = mix(1.0, 0.20, r.g * g_trees * (1.0 - up));
	float sky = mix(1.0, 0.82, r.g * g_trees * (1.0 - up));
	float water = k >= 1.0 ? 0.0 : smoothstep(0.4, 0.6, r.b) * (1.0 - k);
	if (k > 0.0 && d > 230.0) water += (d < 900.0 ? step(near_h(p) + 0.01, level_of(p)) : smoothstep(0.35, 0.65, r.b)) * k;
	vec4 f = haze(at);
	vec3 col = vec3(tone);
	shade_far = lit;
	thin = smoothstep(62.0, 92.0, d);
	EMISSION = mix(col * from_sky(n) * sky, f.rgb, f.a);
	ALBEDO = col * (1.0 - f.a);
	if (water > 0.01) {
		EMISSION = mix(EMISSION, mix(water_col(p, at, mix(1.0, 0.75, r.g * g_trees)), f.rgb, f.a), water);
		ALBEDO *= 1.0 - water;
	}
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += g_sun_col * max(dot(NORMAL, LIGHT), 0.0) * mix(ATTENUATION, shade_far, thin);
	else DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0);
}
