// A spoonful of clarified butter. Warm it turns shiny and clear from below, its furrows go, and it sinks into its own puddle.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform float left = 1.0;               // what is still there of it, 1 to 0
uniform float warm = 0.0;               // 1: it melts
uniform float seed = 0.0;
uniform vec3 warmth = vec3(0.42, 0.29, 0.13);
varying vec3 p;

void vertex() {
	vec3 smooth_ = normalize(VERTEX * vec3(1.0, 1.0, 1.25) - vec3(0.0, 0.0088, 0.0) + 1e-5) * vec3(0.0172, 0.0088, 0.0140) + vec3(0.0, 0.0088, 0.0);
	float gone = 1.0 - left;
	vec3 v = mix(VERTEX, smooth_, smoothstep(0.0, 0.55, gone) * 0.85);
	float a = atan(v.z, v.x);
	float foot = 1.0 - smoothstep(0.0, 0.009, v.y);
	v.xz *= 1.0 + foot * warm * (0.16 + 0.07 * sin(a * 3.0 + seed + TIME * 0.7));      // it runs out at its foot
	p = VERTEX;
	VERTEX = v;
}

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	float low = 1.0 - smoothstep(0.001, 0.011, p.y - 0.004 * sin(p.x * 260.0 + seed) * sin(p.z * 220.0));
	float clear = clamp(warm * (low * 1.1 + smoothstep(0.35, 0.9, 1.0 - left) * 0.6), 0.0, 1.0);
	c = mix(c, vec3(0.62, 0.355, 0.055), clear * 0.82);              // where it is melted the dark iron shows through the gold
	ALBEDO = c * COLOR.r;
	ROUGHNESS = mix(0.62, 0.22, warm);
	SPECULAR = mix(0.18, 0.60, warm);
	IRRADIANCE = vec4(warmth * mix(1.0, 0.75, clear), 1.0);
}
