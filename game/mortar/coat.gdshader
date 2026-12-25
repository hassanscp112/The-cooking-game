// Paste on the end of a pestle or a spoon: it grows out of the tool's own skin in lumps, more and more of them.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
uniform sampler2D skins : filter_nearest_mipmap, repeat_disable;
uniform float amount = 0.0;
uniform float thick = 0.003;
uniform vec3 tone : source_color = vec3(0.8, 0.7, 0.5);
#include "res://liquid/wet.gdshaderinc"
varying float out_;
varying vec3 on;
varying vec3 at;

float skin(vec2 p, vec2 tile) {
	return texture(skins, (tile + clamp(fract(p), 0.02, 0.98)) * vec2(0.25, 0.5)).r;
}

void vertex() {
	float need = 1.0 - 0.80 * amount;                                // where it is lumpiest it sticks first
	float h = smoothstep(need - 0.10, need + 0.45, 0.10 + 0.90 * COLOR.r) * COLOR.g;
	out_ = h;
	on = VERTEX;
	VERTEX += NORMAL * (h * thick - 0.0008);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(atan(on.x, on.y) * 0.9, on.z * 26.0 + on.x * 9.0);
	float g = mix(skin(p, vec2(3.0, 1.0)), skin(p * 1.3, vec2(2.0, 1.0)), 0.5);
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	n *= sign(dot(n, NORMAL));
	NORMAL = normalize(mix(NORMAL, n, 0.65));
	if (out_ * thick < 0.0011 + 0.0008 * (1.0 - g)) {                // its edge is crumbly, not cut
		discard;
	}
	vec4 m = mirror(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize(CAMERA_POSITION_WORLD - at), 0.4);
	ALBEDO = pow(tone, vec3(1.35)) * (0.50 + 0.32 * g) * (0.74 + 0.34 * out_);
	EMISSION = vec3(1.0, 0.72, 0.42) * (m.x * 0.12 + m.y * 0.09 + m.z * 0.05);
}
