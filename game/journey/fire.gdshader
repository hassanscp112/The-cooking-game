// Stones, leaves and flints of the first fire: painted like everything one takes into the hand (look/world.gdshader), and blackened by the flames.
// COLOR.b: 0 a brown stone, 1 a grey one. COLOR.r: how dark it is in the cracks and near the ground, COLOR.g: how much soot settles there.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform float soot = 0.0;

void fragment() {
	vec3 c = texture(paint, UV).rgb * mix(vec3(1.30, 1.08, 0.86), vec3(0.98, 1.10, 1.24), COLOR.b);
	float bite = dot(c, vec3(0.3, 0.59, 0.11));
	float black = step(0.52, soot * COLOR.g * 1.25 - (bite - 0.3) * 0.9);
	ALBEDO = mix(c, c * 0.16 + vec3(0.008), black * 0.9) * COLOR.r;
}
