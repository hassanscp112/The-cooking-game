shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "haze.gdshaderinc"
// Trunks, roots and boughs. The skin is one picture for the whole trunk; its fourth channel says where moss grows, and the moss is a stuff of its own laid on from three sides.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_way : filter_linear_mipmap, repeat_enable;
uniform sampler2D moss : source_color, filter_linear_mipmap, repeat_enable;
uniform float moss_much = 1.0;                                // 0 none, 1 as painted
uniform float wet = 0.0;                                      // 1: it rains, bark gets dark and moss bright
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 at;
varying vec3 face;
varying vec3 seen_at;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	at = VERTEX;
	face = NORMAL;
	vec3 o = blown(foot, v, COLOR.a, 0.0);
	seen_at = foot + v + o;
	VERTEX += (vec4(o, 0.0) * MODEL_MATRIX).xyz / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
}

vec4 mossy(vec3 p, vec3 w) {
	return texture(moss, p.zy * 1.1) * w.x + texture(moss, p.xz * 1.1 + 0.3) * w.y + texture(moss, p.xy * 1.1 + 0.6) * w.z;
}

void fragment() {
	vec4 c = texture(skin, UV);
	vec3 n = normalize(face);
	vec3 round_ = normalize(cross(n, abs(n.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 up = cross(round_, n);
	vec2 k = texture(skin_way, UV).xy * 2.0 - 1.0;
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 m = mossy(at, w);
	float grows = smoothstep(0.42, 0.62, c.a * moss_much + (m.a - 0.5) * 0.7 + 0.15 * (n.y));
	n = normalize(n - round_ * k.x * (1.0 - grows) * 0.6 + up * k.y * (1.0 - grows) * 0.6);
	vec3 col = mix(c.rgb * tint * (1.0 - 0.45 * wet), m.rgb * (1.0 + 0.5 * wet), grows);
	col *= mix(1.0, 0.72, grows * smoothstep(0.62, 0.40, m.a));
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * n, 0.0)).xyz);
	EMISSION = col * from_sky(n, COLOR.r);
	ROUGHNESS = 1.0;
	FOG = hazy(seen_at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
