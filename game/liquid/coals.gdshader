// Coals: photographed ash, glowing where it is dark and deep down between the lumps.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D ash : source_color, filter_nearest, repeat_enable;
uniform float glow = 1.0;              // how much air it gets
uniform float damp = 0.0;                                // 1: water has just run over them
varying float high;

void vertex() {
	high = COLOR.r;
}

void fragment() {
	vec3 c = texture(ash, UV).rgb;
	float dark = 1.0 - clamp(dot(c, vec3(0.3, 0.59, 0.11)) * 3.0, 0.0, 1.0);
	float beat = 0.82 + 0.18 * sin(TIME * 1.6 + UV.x * 23.0 + UV.y * 11.0);
	float hot = clamp((1.25 - high * 0.95) * (0.40 + dark * 0.9), 0.0, 1.0) * beat * glow * (1.0 - 0.75 * damp);
	ALBEDO = c * (0.45 - 0.25 * damp);
	EMISSION = vec3(1.0, 0.10, 0.008) * smoothstep(0.15, 0.70, hot) * 0.85 + vec3(0.9, 0.42, 0.05) * smoothstep(0.55, 0.95, hot);
}
