// A dab of sauce on the meat: amba, tomato, whatever was on the spoon. Many of them in a line run together
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back, shadows_disabled;

uniform sampler2D pulp : filter_linear, repeat_enable;
varying vec3 at;
varying vec3 hue;
varying vec3 up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + vec3(float(INSTANCE_ID) * 0.017);
	hue = COLOR.rgb;
	up = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	vec4 p = texture(pulp, at.xz * 14.0);
	NORMAL = normalize(mix(NORMAL, normalize(up), 0.72));             // one soft line, not a string of pearls
	ALBEDO = hue * vec3(1.0, 0.80, 0.55) * (0.62 + 0.75 * p.r);
	SPECULAR = 0.6;
	ROUGHNESS = 0.28;
}
