// Mint leaves that float in a glass of tea: dark and shining where they are wet, and dull once they have given their taste.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;

uniform sampler2D paint : source_color, filter_nearest_mipmap;
uniform float spent = 0.0;

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	c = mix(c * vec3(1.05, 1.10, 0.95), vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(0.95, 0.92, 0.42), spent * 0.62);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = c;
	float shine = pow(clamp(dot(reflect(-VIEW, NORMAL), normalize((VIEW_MATRIX * vec4(-0.3, 0.9, 0.3, 0.0)).xyz)), 0.0, 1.0), 14.0);
	EMISSION = c * 0.10 + vec3(1.0, 0.80, 0.52) * step(0.62, shine) * 0.16;
}
