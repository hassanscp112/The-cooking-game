// A brook that runs down over stones: dark and clear where it is slow, white where it falls. No mirror, it is too restless and small for one.
// Corner colour: how deep (r), how white (g), how steep (b). UV: across (-1 to 1), metres along it (it runs towards 0).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
uniform float level = -1e6;
uniform vec3 top = vec3(0.3);
uniform vec3 deep = vec3(0.05, 0.06, 0.045);
uniform vec3 foam = vec3(0.60, 0.63, 0.62);
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform float bed = 13.0;
uniform vec3 bed_tint = vec3(1.0);
varying vec3 at;
varying vec4 c0;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	c0 = COLOR;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float fast = mix(0.55, 2.3, c0.b);
	vec2 q = vec2(UV.x * 1.7, UV.y);
	float a = textureLod(drifting, vec2(q.x * 0.36, q.y * 0.115 + TIME * 0.09), 0.0).r;      // long threads that run down
	float b = textureLod(drifting, vec2(q.x * 0.17 + 0.4, q.y * 0.061 + TIME * 0.06), 0.0).r;
	float quick = textureLod(drifting, vec2(q.x * 0.62, q.y * 0.10 + TIME * 0.30), 0.0).r;
	vec2 push = vec2(a - b, quick - a) * 0.55;
	vec3 face = normalize(vec3(push.x * 1.3, 1.0, push.y * 1.3));
	vec3 back = reflect(look, face);
	back.y = abs(back.y);
	float free = sun_free(at, 0.0);
	vec3 shine = mix(air * 0.55, top, smoothstep(0.0, 0.7, back.y)) * 0.8;
	float graze = pow(1.0 - clamp(-look.y, 0.0, 1.0), 4.0);
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) * 0.8 + from_sun(vec3(0.0, 1.0, 0.0), free) + from_fire(at, vec3(0.0, 1.0, 0.0));
	vec3 ground_ = stuff(bed, at.xz + push * 0.03, far, max(-look.y, 0.1)) * bed_tint;
	vec3 col = mix(ground_, deep, smoothstep(0.1, 1.0, c0.r) * 0.55) * light;
	col = mix(col, shine, clamp(0.18 + 0.7 * graze, 0.0, 0.7));
	col += sun_light * pow(max(dot(back, sun_to), 0.0), 60.0) * free * 0.5;
	float n = clamp((mix(a * 0.6 + b * 0.4, quick * 0.65 + a * 0.35, c0.b) - 0.5) * 1.9 + 0.5, 0.0, 1.0);
	float w = smoothstep(0.0, 0.22, c0.g * 1.05 - 0.76 + n * 0.86);
	w = floor(w * 3.0 + 0.5) / 3.0;
	col = mix(col, foam * light * (0.70 + 0.5 * n), w * 0.88);
	ALBEDO = through_air(col, at, eye);
}
