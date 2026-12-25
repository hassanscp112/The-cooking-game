// The herb brush and the wooden spoon: their own paint, and the sauce that is on them. A spoon carries it in a heap
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D pulp : filter_linear, repeat_enable;
uniform vec3 sauce : source_color = vec3(0.0);
uniform float load_ = 0.0;
uniform float pulpy = 0.0;
uniform float ends = -0.03;                   // from there to -z it gets wet
uniform float scoops = 0.0;
varying vec3 at;
varying float heap;

void vertex() {
	heap = 0.0;
	if (scoops > 0.5) {
		vec2 q = (VERTEX.xz - vec2(0.0, -0.095)) / vec2(0.030, 0.042);
		float inside = clamp(1.0 - dot(q, q), 0.0, 1.0);
		if (NORMAL.y > 0.15 && inside > 0.0) {
			float to = 0.001 + 0.016 * sqrt(inside);
			heap = smoothstep(0.02, 0.2, load_);
			VERTEX.y = mix(VERTEX.y, max(VERTEX.y, to * (0.35 + 0.65 * load_)), heap);
			NORMAL = normalize(mix(NORMAL, vec3(q.x * 0.7, 1.0, q.y * 0.7), heap));
		}
	}
	at = VERTEX;
}

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	vec4 p = texture(pulp, at.xz * 11.0);
	float on = smoothstep(ends + 0.012, ends - 0.012, at.z + 0.010 * (p.a - 0.5)) * smoothstep(0.0, 0.25, load_);
	vec3 s = sauce * (0.45 + 1.1 * p.r);
	s = mix(s, vec3(0.78, 0.60, 0.30) * (0.55 + 0.6 * p.r), p.g * pulpy * 0.9);
	s = mix(s, vec3(0.10, 0.21, 0.03), p.b * pulpy);
	float covers = scoops > 0.5 ? max(heap * smoothstep(0.1, 0.3, at.y * 60.0 + 0.6), on * 0.55) : on * (0.45 + 0.40 * load_);
	ALBEDO = mix(c, scoops > 0.5 ? s : mix(c * sauce * 2.2, s, 0.6), covers);
	SPECULAR = 0.5 * covers;
	ROUGHNESS = 0.34;
}
