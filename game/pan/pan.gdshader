// The iron of the pan and of the bowl of coals. Inside, where the fat lies, it shines a little.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
uniform float fat = 0.7;                 // how much of it lies in there, 0 dry
uniform vec3 warmth = vec3(0.16, 0.135, 0.125);
varying float r;

void vertex() {
	r = length(VERTEX.xz);
}

void fragment() {
	vec3 c = texture(paint, UV).rgb * COLOR.r;
	float inside = step(0.5, COLOR.g);
	float wood = step(0.5, COLOR.b);
	float film = fat * inside * (1.0 - smoothstep(0.105, 0.128, r));
	ALBEDO = mix(c, c * 0.72 + vec3(0.020, 0.012, 0.003), film);
	ROUGHNESS = mix(mix(0.62, 0.85, wood), 0.28, film);
	METALLIC = 0.0;
	SPECULAR = mix(mix(0.22, 0.1, wood), 0.50, film);
	IRRADIANCE = vec4(warmth, 1.0);
}
