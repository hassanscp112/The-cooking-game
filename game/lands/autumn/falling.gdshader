// Falling leaves: a box of them that goes along with the eye. Each tumbles and sails to and fro as it comes down. How many fall and which colour they have
// says a small map of what stands over this spot (falls.png: how thick the crowns are (r), how red (g)).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;      // it leaves no depth, or every leaf would get an ink line

#include "res://lands/light.gdshaderinc"
uniform sampler2D over : filter_linear, repeat_disable, hint_default_black;
uniform vec3 tint[8];
uniform float level = -1e6;
uniform float much = 0.5;                                     // 0: none falls, 1: a gust shakes the trees
uniform vec3 box = vec3(26.0, 13.0, 26.0);
varying vec3 at;
varying vec3 way;
varying vec3 own;
varying vec2 leaf;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 mid = eye + vec3(ahead.x, ahead.y * 0.5, ahead.z) * box.x * 0.42 + vec3(0.0, 2.0, 0.0);
	vec3 p = VERTEX * box;
	float luck = UV2.x;
	float t = TIME * (0.9 + 0.5 * luck);
	float sail = sin(t * 1.9 + luck * 60.0);                  // it slides to one side, stops, slides back
	p.y -= TIME * (0.55 + 0.45 * luck) + 0.16 * cos(t * 3.8 + luck * 120.0);
	p.xz += vec2(0.86, 0.32) * TIME * (0.30 + 0.35 * luck) + vec2(cos(luck * 40.0), sin(luck * 40.0)) * 0.42 * sail;
	at = mid + mod(p - mid + box * 0.5, box) - box * 0.5;
	vec2 here = at.xz / NEAR_WIDE + 0.5;
	vec2 o = textureLod(over, here, 0.0).rg;
	float d = distance(at, eye);
	float size = max(0.040 * (0.75 + 0.6 * luck), d * 0.0030);
	vec2 e = abs(at.xz - mid.xz) / (box.xz * 0.5);
	size *= smoothstep(1.0, 0.85, max(e.x, e.y)) * step(UV2.y, much * (0.10 + 0.90 * o.r)) * step(0.7, d);
	float a = t * 2.6 + luck * 30.0;
	float b = sail * 1.0;
	vec3 side = normalize(vec3(cos(a), sin(b) * 0.7, sin(a)));
	vec3 long_ = normalize(cross(side, vec3(sin(b) * 0.8, 1.0, 0.3 * cos(a))));
	way = normalize(cross(long_, side));
	way *= sign(way.y + 1e-4);
	leaf = UV;
	VERTEX = at + (side * UV.x * 0.80 + long_ * UV.y) * size;
	at = VERTEX;
	float q = clamp(mix(0.52 + 0.18 * luck, 0.08 + 0.36 * luck, step(fract(luck * 37.0), o.g)), 0.0, 0.98) * 7.0;
	int i = int(q);
	own = mix(tint[i], tint[min(i + 1, 7)], fract(q)) * 1.1;
}

void fragment() {
	if (abs(leaf.x) + abs(leaf.y) * 0.62 > 0.86 - 0.30 * leaf.y || (CAMERA_POSITION_WORLD.y - land_at.y) < level) {      // pointed at one end, broad at the other
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	float free = sun_free(at, 3.0);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0);
	vec3 col = own * (from_sky(way) + sun_light * free * clamp(dot(way, sun_to) * 0.5 + 0.5, 0.0, 1.0) + from_fire(at, normalize(fire_at - at)));
	col += own * own * vec3(1.35, 1.45, 1.0) * sun_light * through * free;
	ALBEDO = through_air(col, at, eye);
	ALPHA = 0.98;
}
