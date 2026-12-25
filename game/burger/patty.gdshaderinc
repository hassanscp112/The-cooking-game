// The shape of a patty, from a ball to a disc with a torn, lacy edge. The same net for all of them: the picture card pulls it into shape.
// Zero is under its middle, on the iron.
uniform float tall = 0.056;              // how high it stands, metres
uniform float broad = 0.028;             // how far it reaches
uniform float corner = 2.0;              // 2: a ball .. 6: a disc with round edges
uniform float rag = 0.0;                 // how torn its edge is
uniform float lace = 0.0;                // how far the crisp skirt reaches, metres
uniform float seed = 0.0;
uniform vec2 tilt = vec2(0.0);           // one side of it is thicker, metres a metre
uniform float bitten = 0.0;              // 0 whole .. 1 gone

float wild(float a) {
	return 0.34 * sin(a * 2.0 + seed) + 0.40 * sin(a * 3.0 + seed * 1.7) + 0.36 * sin(a * 5.0 - seed * 2.3) + 0.34 * sin(a * 8.0 + seed * 3.1) + 0.32 * sin(a * 13.0 - seed * 1.1);
}

float edge_at(float a) {
	return broad * (1.0 + rag * 0.085 * wild(a) + 0.02 * sin(a * 2.0 + seed));
}

// q.x: round it, 0..1. q.y: along its side, 0 under its middle .. 1 on top of it. skirt: 0 the meat, else how far out on the skirt
vec3 patty(vec2 q, float skirt, out vec3 n) {
	float a = q.x * 6.2831853;
	vec2 way = vec2(cos(a), sin(a));
	float far = edge_at(a);
	if (skirt > 0.001) {
		float w = lace * (0.55 + 0.45 * sin(a * 7.0 + seed * 5.0) * sin(a * 3.0 - seed));
		float r = far * mix(0.955, 0.985, clamp(rag, 0.0, 1.0)) + w * (skirt - 0.25);
		n = vec3(way.x * 0.25, 1.0, way.y * 0.25);
		return vec3(way.x * r, 0.0007 + 0.0011 * sin(a * 11.0 + skirt * 4.0 + seed) * skirt + 0.0007, way.y * r);
	}
	float t = q.y * 3.14159265;
	float s = max(sin(t), 0.0);
	float c = cos(t);
	float out_ = pow(s, 2.0 / corner);
	float up = -sign(c) * pow(abs(c), 2.0 / corner);
	n = normalize(vec3(way.x * pow(out_, corner - 1.0) / broad, sign(up) * pow(abs(up), corner - 1.0) / (tall * 0.5), way.y * pow(out_, corner - 1.0) / broad));
	float r = mix(broad * out_, far * out_, out_ * out_);
	vec3 p = vec3(way.x * r, tall * 0.5 * (1.0 + up), way.y * r);
	float top = smoothstep(0.35, 1.0, p.y / tall);
	p.y += dot(p.xz, tilt) * top;
	p.y += top * tall * (0.10 * sin(p.x * 160.0 + seed) * sin(p.z * 140.0 - seed) + 0.06 * sin(p.x * 310.0 - p.z * 270.0)) * smoothstep(3.0, 6.0, corner);
	return p;
}
