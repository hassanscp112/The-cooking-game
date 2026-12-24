// Seeds, cloves, splinters: a grey skin from a photo scan, in the colour of what it is. A broken face has the colour of its inside.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
uniform sampler2D skins : filter_nearest_mipmap, repeat_disable;
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying flat vec3 skin;
varying flat vec3 inner;
varying flat vec2 tile;
varying flat float wet;
varying float broken;

vec3 lin(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	skin = lin(COLOR.rgb);
	inner = lin(INSTANCE_CUSTOM.rgb);
	wet = INSTANCE_CUSTOM.a;
	float k = floor(COLOR.a * 8.0);
	tile = vec2(mod(k, 4.0), floor(k / 4.0));
	broken = UV2.x;
}

void fragment() {
	float b = step(0.5, broken);
	vec2 which = mix(tile, vec2(3.0, 0.0), b);
	float g = texture(skins, (which + clamp(UV, 0.03, 0.97)) * vec2(0.25, 0.5)).r;
	vec3 c = mix(skin, inner, b) * (0.35 + 0.75 * g);
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec4 m = mirror(normalize(n_), v, wet);
	ALBEDO = c * (1.0 - 0.22 * wet);
	EMISSION = vec3(1.0, 0.72, 0.42) * (m.x * 0.34 + m.y * 0.05);
}
