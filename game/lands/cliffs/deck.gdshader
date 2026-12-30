// The clouds that come in from the sea: each a card with a real heap painted on it, seen from four heights (tools/art/lands/cliffs_clouds.py). They hang some hundred metres up, sail with
// the wind and hide each other; the hour lights them from where the sun stands. Right overhead they thin out, because a card has no other side.
// Drawn after the sky and before everything else. lands/cliffs/cliffs.gd lays them out, the furthest first, and gives them the hour's colours and the gale.
shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://lands/light.gdshaderinc"
uniform sampler2D fleet : filter_nearest, repeat_disable, hint_default_transparent;
uniform vec3 top = vec3(0.3);
uniform vec3 cloud = vec3(0.8);
uniform vec3 under = vec3(0.5);
uniform vec3 disc = vec3(0.0);
uniform float there = 1.0;                                    // on the way to a neighbour's sky: less
uniform float box = 11000.0;                                  // metres from one side of their field to the other
uniform float cover = 0.5;                                   // how many of them are there
uniform float swell = 1.0;                                    // how much bigger they are in a storm
const vec2 CELLS = vec2(8.0, 4.0);
const float ROWS[4] = {0.087, 0.384, 0.768, 1.222};          // the heights they were painted from, as angles
varying flat vec4 who;                                        // which cloud, which row, which way round, how much of it there is
varying flat vec3 to_it;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 at = (MODEL_MATRIX[3].xyz - land_at);
	vec2 gone = -clouds.zw / max(clouds.y, 1e-6);
	at.xz = fract((at.xz + gone - eye.xz) / box + 0.5) * box - box * 0.5;      // the same few come again and again, but never within one look
	float edge = 1.0 - smoothstep(0.40, 0.49, length(at.xz) / box);
	at.y -= eye.y;
	vec3 way = normalize(at);
	float up = asin(clamp(way.y, -1.0, 1.0));
	float size = length(MODEL_MATRIX[0].xyz) * swell;
	int row = up < 0.23 ? 0 : (up < 0.57 ? 1 : (up < 0.99 ? 2 : 3));
	vec3 right = normalize(vec3(-way.z, 0.0, way.x));
	vec3 over = normalize(cross(right, way));
	over *= sign(over.y + 1e-4);
	float turned = INSTANCE_CUSTOM.y > 0.5 ? -1.0 : 1.0;
	who = vec4(floor(INSTANCE_CUSTOM.x * 7.99), float(row), turned, edge * smoothstep(1.30, 1.02, up) * there * smoothstep(-0.04, 0.0, cover - INSTANCE_CUSTOM.z));
	to_it = way;
	at += (right * VERTEX.x + over * VERTEX.y * 0.625) * size;
	VERTEX = (VIEW_MATRIX * vec4(at + land_at + eye, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 1e-6;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION.z = -POSITION.w * 0.99998;
#endif
}

void fragment() {
	vec2 q = UV;
	if (who.z < 0.0) {
		q.x = 1.0 - q.x;
	}
	vec4 c = textureLod(fleet, (vec2(who.x, who.y) + clamp(q, 0.004, 0.996)) / CELLS, 0.0);
	c.a *= who.w;
	if (c.a < 0.02) {
		discard;
	}
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 way = normalize(mat3(INV_VIEW_MATRIX) * v.xyz);
	float to_sun = max(dot(way, sun_to), 0.0);
	vec3 low = air + air_glow * pow(to_sun, 4.0);
	vec3 right = normalize(vec3(-to_it.z, 0.0, to_it.x));
	vec3 over = normalize(cross(right, to_it));
	over *= sign(over.y + 1e-4);
	vec2 f = (c.rg * 2.0 - 1.0) * vec2(who.z, 1.0);
	vec3 face = normalize(right * f.x + over * f.y - to_it * sqrt(max(1.0 - dot(f, f), 0.02)));
	float belly = smoothstep(0.35, 1.0, to_it.y);              // from below one sees little but shade
	float lit = clamp(dot(face, sun_to) * mix(0.62, 0.30, belly) + mix(0.42, 0.24, belly), 0.0, 1.0);
	float thin = 1.0 - c.b;
	vec3 puff = mix(under, cloud, floor(lit * mix(0.55, 1.0, thin) * 7.0 + 0.5) / 7.0);
	puff += air_glow * pow(to_sun, 6.0) * thin * 1.6 + disc * pow(to_sun, 24.0) * thin * 0.5;
	ALBEDO = mix(puff, low, exp(-max(to_it.y, 0.0) * 9.0) * 0.86);
	ALPHA = c.a;
}
