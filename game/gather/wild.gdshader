// Herbs, moss and bushes that grow in the forest: thin leaves seen from both sides. They sway a little, and give way to a hand that goes
// through them. Lit like everything else that stands in the forest.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;

#include "res://look/evening.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform float sway = 0.05;                 // for every metre of height
uniform float lift = 1.0;                  // so much brighter than its picture: what one is meant to find
uniform vec3 tone = vec3(1.0);             // and a little more yellow or brown than its picture: the shade under the trees is blue
uniform float leafy = 1.0;                 // 1: the sun shines through it
uniform float bark_from = 2.0;             // from here on to the right its picture is bark: no light comes through that
uniform float open = -1.0;                 // dry earth over a truffle: so many of its nine clods are scraped away. The corner colour says where a clod's middle is, and which it is
uniform vec4 hand = vec4(0.0, -9.0, 0.0, 0.0);      // where it is, and how much it stirs, 0 to 1
varying vec3 at;
varying vec3 face;

void vertex() {
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	if (open >= 0.0) {
		vec2 mid = (COLOR.rg - 0.5) * 0.3;
		float away = clamp(open - floor(COLOR.b * 9.0 + 0.001), 0.0, 1.0);
		vec2 out_ = normalize(mid + vec2(0.002, 0.001));
		float t = away * 0.75;                  // it tips over outwards and stays lying there, smaller
		vec3 p = v - vec3(mid.x, 0.012, mid.y);
		vec3 ax = vec3(out_.y, 0.0, -out_.x);
		p = p * cos(t) + cross(ax, p) * sin(t) + ax * dot(ax, p) * (1.0 - cos(t));
		n = n * cos(t) + cross(ax, n) * sin(t) + ax * dot(ax, n) * (1.0 - cos(t));
		p *= mix(1.0, 0.66, away);
		vec2 to = out_ * (0.105 + 0.045 * fract(COLOR.b * 7.3)) * away;
		v = p + vec3(mid.x + to.x, 0.012 + 0.09 * sin(away * PI) * (1.0 - away) + 0.004 * away, mid.y + to.y);
	}
	at = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	face = normalize(mat3(MODEL_MATRIX) * n);
	float up = max(v.y, 0.0);
	vec2 push = vec2(sin(TIME * 1.1 + at.x * 2.3 + at.z), cos(TIME * 0.8 + at.z * 1.9)) * sway;
	vec2 off = at.xz - hand.xz;
	float near = hand.w * (1.0 - smoothstep(0.03, 0.22, length(off))) * step(0.001, sway);
	push += normalize(off + vec2(0.0001)) * near * 0.55 + vec2(sin(TIME * 21.0 + at.x * 40.0), cos(TIME * 18.0)) * near * 0.10;
	at.xz += push * up;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = n;
}

void fragment() {
	vec4 q = texture(paint, UV);
	if (q.a < 0.5) {
		discard;
	}
	vec3 n = normalize(face) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 c = q.rgb * lift * tone * (FRONT_FACING ? vec3(1.0) : vec3(0.86, 0.92, 0.80));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c;
	float nl = clamp(dot(n, sun_to) * 0.85 + 0.15, 0.0, 1.0);
	float thin = leafy * step(UV.x, bark_from);
	float through = thin * (0.45 + 0.55 * pow(max(dot(normalize(at - CAMERA_POSITION_WORLD), sun_to), 0.0), 2.0));
	vec3 sunny = sun_light * max(vec3(nl), through * vec3(1.0, 1.05, 0.55)) * sun_sees(at);
	EMISSION = c * (from_sky(normalize(n + vec3(0.0, 0.5, 0.0))) + sunny + from_fire(at, n, 1.0, 0.6 * thin));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
