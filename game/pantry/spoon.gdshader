// What lies in the hollow of the tasting spoon: a sip of whatever it was dipped into.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform vec2 size = vec2(0.05);          // of this mesh, metres
uniform vec3 colour : source_color = vec3(0.5, 0.3, 0.1);
uniform float full = 1.0;                // 1 to the brim, 0 empty

void fragment() {
	vec2 p = (floor(UV * size * 900.0) + 0.5) / 900.0 - size * 0.5;
	float r = length(p / (size * 0.5));
	if (r > sqrt(full) * 0.98) {
		discard;
	}
	float t = floor(TIME * 7.0) / 7.0;
	float ring = sin(r * 13.0 - t * 5.0) * 0.5 + sin(p.x * 330.0 + t * 2.0) * 0.25;
	ALBEDO = colour * 0.70 * (0.92 + 0.10 * ring) * mix(1.0, 0.72, smoothstep(0.72, 0.98, r / sqrt(full)));
	vec2 q = p - vec2(-0.008, 0.013);
	EMISSION = vec3(0.55, 0.50, 0.42) * step(length(q * vec2(1.0, 2.6) + vec2(0.0, 0.001 * sin(t * 3.0))), 0.0062);     // the light on it
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	NORMAL = normalize(NORMAL + vec3(ring * 0.10, 0.0, ring * 0.07));
}
