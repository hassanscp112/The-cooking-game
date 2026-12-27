// Seeds, cloves, splinters: a grey skin from a photo scan, in the colour of what it is. A broken face has the colour of its inside.
// They are drawn after the ink of the whole picture and bring their own thin line: that ink would scratch every flat of a tiny ball.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back, depth_draw_always;
uniform sampler2D skins : filter_nearest, repeat_disable;
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying flat vec3 skin;
varying flat vec3 inner;
varying flat vec2 tile;
varying flat float wet;
varying float broken;
varying float ink;

vec3 lin(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	skin = COLOR.rgb;                                          // the engine has already turned this one into light
	inner = lin(INSTANCE_CUSTOM.rgb);
	wet = INSTANCE_CUSTOM.a;
	float k = floor(COLOR.a * 8.0);
	tile = vec2(mod(k, 4.0), floor(k / 4.0));
	broken = UV2.x;
	ink = UV2.y;
}

void fragment() {
	float b = step(0.5, broken);
	vec2 which = mix(tile, vec2(3.0, 0.0), b);
	float g = texture(skins, (which + clamp(UV, 0.03, 0.97)) * vec2(0.25, 0.5)).r;
	vec3 n = normalize(n_);
	vec3 c = mix(skin * (0.35 + 0.75 * g), inner * (0.55 + 0.60 * g), b);
	c *= 1.0 - 0.74 * step(0.5, ink);                          // flat things bring their own dark edge
	c *= 1.0 - 1.1 * max(ink, 0.0) * step(ink, 0.45);                   // leaves below other leaves
	c *= 0.74 + 0.32 * smoothstep(-0.5, 0.9, n.y);             // it lies among others: less light from below
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float face = dot(n, v);
	float turn = length(vec2(dFdx(face), dFdy(face)));         // how far it turns away within one pixel
	float line = (1.0 - smoothstep(0.7, 1.6, face / max(turn, 0.001))) * (1.0 - smoothstep(0.22, 0.45, turn)) * step(0.02, turn) * step(-0.5, ink);      // less than 0: a thin bent thing, that has its own edge
	vec4 m = mirror(n, v, wet);
	ALBEDO = c * (1.0 - 0.22 * wet) * (1.0 - 0.72 * line);
	EMISSION = vec3(1.0, 0.72, 0.42) * (m.x * 0.34 + m.y * 0.05) * (1.0 - line);
	ALPHA = 1.0;
}
