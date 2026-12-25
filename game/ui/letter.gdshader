// A dough letter in the soup: what is under the soup is only soup to the eye, what looks out is wet with it. A relative of liquid/bit.gdshader.
shader_type spatial;
render_mode cull_back, specular_disabled, ambient_light_disabled;
uniform sampler2D skin : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 broth = vec3(0.6, 0.33, 0.09);
uniform float level = 0.0;                // how high the soup stands, in the world
uniform float lit = 0.0;                  // 1: this is the word one points at
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying float over;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	over = at.y - level;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(n_);
	vec3 soup = broth * broth * (0.6 + 0.4 * broth);
	vec3 c = texture(skin, UV).rgb;
	c = mix(vec3(0.84, 0.70, 0.54), c, 0.14);                  // fine dough, nearly smooth
	c = mix(vec3(dot(c, vec3(0.34))), c, 0.66) * vec3(1.18, 1.04, 1.04);
	float wet = 1.0 - smoothstep(0.0, 0.010, over);
	c = mix(c, c * soup * 2.2, (0.10 + 0.55 * wet) * (1.0 - 0.7 * lit));
	c = mix(soup * 0.80, c, smoothstep(-0.0040, 0.0030, over));
	vec4 m = mirror(n, v, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c;
	EMISSION = lamp * (m.x * 0.22 + m.y * 0.04 + m.z * 0.05) + c * vec3(0.24, 0.19, 0.13) * (1.0 + 2.2 * lit);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0) * 1.2 / PI;
}
