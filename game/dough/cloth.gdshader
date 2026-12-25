// Thin linen, seen from both sides. The picture lies once on the whole cloth
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	float hollow = FRONT_FACING ? COLOR.r : 1.0 - COLOR.r;
	c *= mix(0.52, 1.12, smoothstep(0.10, 0.75, hollow));
	ALBEDO = FRONT_FACING ? c : c * 0.82;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.95;
}
