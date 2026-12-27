// The clay jar. Outside it stands in the evening like everything there. Inside, its fire lights it from below, and the wall tells how hot
// it is: a cold one is black with soot, in a hot one the soot has burnt off and the clay is pale. One sees that before one slaps a bread on it.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
#include "res://look/carved.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
uniform float hot = 0.7;                          // 0 cold .. 1 as hot as it gets
uniform vec2 power = vec2(1.0);                   // flames and embers
const vec3 BLAZE = vec3(0.0, 0.17, 0.0);
varying vec3 p;
varying vec3 at;
varying vec3 n_;

void vertex() {
	p = VERTEX;
	n_ = NORMAL;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	carved_p = carved_at(VERTEX);
	carved_n = carved_side(NORMAL);
}

void fragment() {
	vec3 c = carve(texture(paint, UV).rgb, carved_p, carved_n);
	float inside = COLOR.r;
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	float up = clamp((p.y - 0.08) / 0.74, 0.0, 1.0);
	float clean = smoothstep(-0.10, 0.10, hot * 1.45 - 0.12 - up * 0.62 + (sqrt(grey) - 0.55) * 0.5);      // it burns off from the fire upwards
	vec3 room = mix(c * 0.07 + vec3(0.004, 0.003, 0.003), c, clean);
	vec3 to = BLAZE - p;
	float d2 = dot(to, to);
	float nl = clamp(dot(normalize(n_), to) / sqrt(d2 + 0.004) * 0.6 + 0.4, 0.0, 1.0);
	float flick = 0.88 + 0.08 * sin(TIME * 7.0) + 0.06 * sin(TIME * 17.0 + 2.0 * sin(TIME * 3.0));
	vec3 light = vec3(1.0, 0.40, 0.13) * (power.x * 0.55 * flick + power.y * 0.45) * nl * 0.30 / (0.05 + d2);
	light = light / (1.0 + 0.30 * light.r);
	light += vec3(1.0, 0.36, 0.10) * (0.10 * power.y + 0.16 * hot);                                       // what the walls throw at each other
	vec3 in_light = room * (light * COLOR.g + from_sky(face) * smoothstep(0.45, 1.0, up) * 0.8 + from_fire(at, face, 0.85, 0.0) * smoothstep(0.80, 1.0, up));
	// the thick lip catches some of it from below, and so does the clay round the hole at its foot
	float lip = smoothstep(0.76, 0.83, p.y) * smoothstep(0.34, 0.25, length(p.xz)) * 0.30;
	vec2 hole = vec2(p.x, p.y - 0.10);
	float mouth = smoothstep(0.24, 0.30, p.z) * 0.012 / (0.006 + dot(hole, hole)) * step(0.0, p.y);
	vec3 glow = vec3(1.0, 0.42, 0.12) * (lip + mouth) * (power.x * flick * 0.6 + power.y * 0.4);
	vec3 evening_ = c * COLOR.g * (from_sky(face) + from_fire(at, face, 0.85, 0.0));
	EMISSION = mix(evening_ + c * glow, in_light, inside);
	ALBEDO = mix(c * COLOR.g, room * 0.03, inside);
}
