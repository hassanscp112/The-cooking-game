// The cliffs by the sea: level layers, hard and pale or soft and dark (beds, by UV.y), broken into blocks; grass on the ledges, black and yellow where the spray reaches.
// Corner colour: how open it lies (r), grass (g), wet from the sea (b). UV: along the cliff / 64 m, height among the layers / 64 m.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "res://lands/sea/sea.gdshaderinc"
uniform sampler2D foam_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D beds : filter_linear_mipmap, repeat_enable;
uniform float which[5];                                       // hard stone, soft stone, grass, black foot, lichen
uniform vec3 tint[5];
uniform vec2 usual = vec2(0.42, 0.10);
uniform float ragged = 1.3;
uniform float flat_ = 0.25;
uniform float plain = 0.0;
uniform float level = -1e6;
varying vec3 at;
varying vec3 way;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float luck(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 cut = mat3(INV_VIEW_MATRIX) * normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cut *= sign(dot(cut, way) + 1e-5);
	vec3 face = normalize(mix(normalize(way), cut, flat_));
	float upright = smoothstep(0.86, 0.55, face.y);
	vec2 p = vec2(UV.x, -UV.y) * 64.0;
	float dot_ = length(vec2(dFdy(at.y), dFdx(at.y)));
	float lod = max(log2(max(dot_, 0.002) * 16.0) + 0.3, 0.0);
	vec4 bed = textureLod(beds, vec2(0.5, UV.y), lod);
	vec4 one = textureLod(beds, vec2(0.5, UV.y), 0.0);
	vec3 out_ = normalize(vec3(way.x, 0.0, way.z) + 1e-5);
	face = normalize(face + vec3(0.0, (bed.b - 0.5) * 1.7, 0.0) * upright);
	float along = max(dot(-look, face), 0.05);
	vec3 a = stuff(which[0], p, far, along) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec3 b = stuff(which[1], p * 1.3, far, along) * tint[1];
	float soft = smoothstep(0.62, 0.30, bed.r - bite * 0.35);
	vec3 col = mix(a, b, soft);
	col *= mix(1.0, 0.70 + 0.60 * bed.g, 0.75 * upright);
	col *= mix(vec3(1.0), mix(vec3(1.10, 0.99, 0.86), vec3(0.90, 0.98, 1.06), bed.a), 0.8);
	// every layer is broken into blocks of its own: an upright gap ends at the layer over it and under it
	float close = smoothstep(70.0, 25.0, far) * upright;
	if (close > 0.0) {
		float wide = 1.3 + 3.2 * one.g;
		float u = p.x / wide + one.a * 7.0 + floor(UV.y) * 0.37;
		float f = min(fract(u), 1.0 - fract(u)) * wide;
		col *= 1.0 - 0.55 * smoothstep(0.05 + far * 0.0016, 0.0, f) * close;
		col *= mix(1.0, 0.80 + 0.40 * luck(vec2(floor(u), floor(one.a * 255.0 + 0.5))), close * 0.8);
	}
	// where water runs down, and what grows there
	float run = textureLod(drifting, vec2(p.x * 0.027, p.y * 0.0021), 0.0).r + 0.55 * textureLod(drifting, vec2(p.x * 0.11, p.y * 0.0052 + 0.3), 0.0).r;
	col *= 1.0 - 0.42 * smoothstep(0.90, 1.10, run) * upright;
	float moss = smoothstep(1.02, 0.80, run + 0.9 * smoothstep(-0.2, 0.9, bed.r * 2.0 - 1.0)) * upright;
	col = mix(col, col * vec3(0.72, 0.92, 0.50) * 1.12, moss * 0.55);
	float mottled = textureLod(drifting, vec2(p.x * 0.047, p.y * 0.061) + 0.17, 0.0).r;
	// grey green above, yellow just over the spray, black below it
	float over = at.y + (mottled - 0.5) * 7.0;
	float yellow = smoothstep(3.6, 5.6, over) * smoothstep(13.0, 7.0, over) * smoothstep(0.50, 0.66, mottled + bite * 0.6);
	col = mix(col, stuff(which[4], p, far, along) * tint[4], yellow * 0.75);
	float wet = max(COLOR.b, smoothstep(4.4, 2.6, over + bite * 3.0));
	col = mix(col, stuff(which[3], p, far, along) * tint[3], smoothstep(0.35, 0.65, wet - bite * 0.5));
	if (COLOR.g > 0.02) {
		vec3 g = stuff(which[2], at.xz + vec2(0.0, at.y * 0.7), far, along) * tint[2];
		float on = smoothstep(0.44, 0.56, COLOR.g - bite * ragged * min(COLOR.g * 6.0, 1.0));
		col = mix(col, g, on);
		face = normalize(mix(face, normalize(way), on));
	}
	col = mix(col, vec3(0.42), plain);
	vec3 off = vec3(out_.x, 0.0, out_.z) * 2.6 * smoothstep(0.92, 0.6, way.y);
	float base = shore_at(at.xz + off.xz).x;
	float free = sun_free(at + off, max(at.y + base, 0.0) + 0.6);
	float open = COLOR.r * mix(1.0, 0.62 + 0.76 * smoothstep(0.25, 0.75, bed.b), 0.6 * upright);
	col *= from_sky(face) * open + from_sun(face, free * mix(0.5, 1.0, min(open * 1.3, 1.0))) + from_fire(at, face);
	// the water that has just been thrown at it runs off again
	if (at.y < 9.0 && far < 260.0) {
		vec4 s = shore_at(at.xz + off.xz * 1.5);
		float ago = since_crest(at.xz, s);
		float big = sets(dot(at.xz, comes) + s.z) * s.w * high;
		float up_ = big * 1.9 * exp(-ago * 2.2) * (0.6 + mottled) - 0.4;
		float net = texture(foam_map, vec2(p.x * 0.21, p.y * 0.075 - clock * 0.10)).r * 0.62 + texture(foam_map, vec2(p.x * 0.55 + 0.3, p.y * 0.19 - clock * 0.24)).r * 0.38;      // it runs off in torn threads
		float white = smoothstep(0.62, 0.74, net + 0.30 * smoothstep(0.0, -1.6, at.y - up_) - 0.62 * smoothstep(-0.8, 0.3, at.y - up_));
		col = mix(col, vec3(0.78, 0.81, 0.80) * (sky_up * open + sun_light * free * 0.6), floor(white * 3.0 + 0.5) / 3.0 * 0.70);
	}
	ALBEDO = through_air(col, at, eye);
}
