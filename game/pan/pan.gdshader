// The iron of the pan and of the bowl of coals. Inside, where the fat lies, it shines a little.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
uniform float fat = 0.7;                 // how much of it lies in there, 0 dry
uniform float shine = 1.0;               // how much of a mirror that fat is: on a wide flat plate a lamp would lie in it like a moon
uniform vec2 edge = vec2(0.105, 0.128);   // the fat ends here, metres from the middle
uniform vec3 warmth = vec3(0.16, 0.135, 0.125);
uniform vec4 crusts[8];                  // what stuck to it: x, z, how wide, how black
varying float r;
varying vec2 p;

void vertex() {
	r = length(VERTEX.xz);
	p = VERTEX.xz;
}

void fragment() {
	vec3 c = texture(paint, UV).rgb * COLOR.r;
	float inside = step(0.5, COLOR.g);
	c *= 1.0 + 0.55 * inside * (1.0 - smoothstep(edge.x - 0.015, edge.y, r));      // the black floor must not be a hole
	float wood = step(0.5, COLOR.b);
	float film = fat * inside * (1.0 - smoothstep(edge.x, edge.y, r));
	float stuck = 0.0;
	float black = 0.0;
	for (int i = 0; i < 8; i++) {
		float d = length(p - crusts[i].xy) / max(crusts[i].z, 0.0001);
		float torn = fract(sin(dot(floor(p * 420.0), vec2(12.99, 78.23))) * 43758.55);
		float here = step(d, 0.55 + 0.45 * torn) * step(0.001, crusts[i].z) * inside;
		stuck = max(stuck, here * (0.65 + 0.35 * torn));
		black = max(black, here * crusts[i].w);
	}
	film *= 1.0 - stuck * 0.7;
	c = mix(c, mix(vec3(0.20, 0.075, 0.020), vec3(0.008, 0.006, 0.005), smoothstep(0.35, 0.95, black)), stuck);
	ALBEDO = mix(c, c * 0.72 + vec3(0.020, 0.012, 0.003), film);
	ROUGHNESS = mix(mix(0.62, 0.85, wood), mix(0.55, 0.38, shine), film);
	METALLIC = 0.0;
	SPECULAR = mix(mix(0.22, 0.1, wood), mix(0.24, 0.27, shine), film);
	IRRADIANCE = vec4(warmth, 1.0);
}
