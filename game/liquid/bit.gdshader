// A piece of food in the soup. What is under the soup is only soup to the eye, what looks out is wet with it.
shader_type spatial;
render_mode cull_back, specular_disabled, ambient_light_disabled;
uniform sampler2D skin : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying flat vec3 soup;
varying flat float far;
varying flat float warm;                  // from the camp fire, as much as the soup around it gets
varying float over;                       // metres above the soup

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	soup = COLOR.rgb * COLOR.rgb * (0.6 + 0.4 * COLOR.rgb);
	far = INSTANCE_CUSTOM.y;
	warm = INSTANCE_CUSTOM.z;
	over = at.y - MODEL_MATRIX[3].y - INSTANCE_CUSTOM.x;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(n_);
	vec3 c = texture(skin, UV).rgb;
	float wet = 1.0 - smoothstep(0.0, 0.010, over);            // the soup creeps up on it: no hard line between the two
	c = mix(c, c * max(soup * 2.2, vec3(0.34)), 0.30 + 0.25 * wet);             // a coat of soup. A dark one must not make coal of it
	c = mix(soup * 0.80, c, smoothstep(-0.0015, 0.0055, over));
	vec4 m = mirror(n, v, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c;
	EMISSION = lamp * (m.x * 0.34 + m.y * 0.05 + m.z * 0.05) + c * (vec3(0.24, 0.18, 0.115) * (1.0 + 1.4 * far) + vec3(1.0, 0.80, 0.58) * warm);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0) * 1.2 / PI;
}
